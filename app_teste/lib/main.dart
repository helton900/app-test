import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const catalogoUrl =
    'https://raw.githubusercontent.com/helton900/app-test/main/catalogo.json';
const suporte = 'https://wa.me/258841960180';
const dourado = Color(0xFFD4AF37);

final favoritos = ValueNotifier<Set<String>>({});

Future<void> abrir(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

Future<void> alternarFavorito(String id) async {
  final novo = {...favoritos.value};
  if (!novo.remove(id)) novo.add(id);
  favoritos.value = novo;
  final p = await SharedPreferences.getInstance();
  await p.setStringList('favoritos', novo.toList());
}

void main() => runApp(const MegaFlix());

class MegaFlix extends StatelessWidget {
  const MegaFlix({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MEGA FLIX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: dourado,
        scaffoldBackgroundColor: const Color(0xFF0B0B0B),
      ),
      home: const Inicio(),
    );
  }
}

class Capa extends StatelessWidget {
  const Capa(this.item, {super.key});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final nome = Container(
      color: const Color(0xFF2C2A22),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Text(item['titulo'], textAlign: TextAlign.center),
    );
    final miniatura = Image.network(
      'https://img.youtube.com/vi/${item['yt']}/hqdefault.jpg',
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => nome,
    );
    final capa = (item['capa'] ?? '') as String;
    if (capa.isEmpty) return miniatura;
    return Image.network(capa,
        fit: BoxFit.cover, errorBuilder: (_, __, ___) => miniatura);
  }
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  List<Map<String, dynamic>> itens = [];
  String busca = '';
  int aba = 0;
  bool aCarregar = true;

  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    final p = await SharedPreferences.getInstance();
    favoritos.value = (p.getStringList('favoritos') ?? []).toSet();
    var texto = p.getString('catalogo');
    try {
      final r = await http
          .get(Uri.parse(catalogoUrl))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        jsonDecode(r.body);
        texto = utf8.decode(r.bodyBytes);
        await p.setString('catalogo', texto);
      }
    } catch (_) {
      // Sem internet: usa a ultima lista guardada.
    }
    if (!mounted) return;
    setState(() {
      if (texto != null) {
        itens = List<Map<String, dynamic>>.from(jsonDecode(texto));
      }
      aCarregar = false;
    });
  }

  bool visivel(Map<String, dynamic> i) {
    final naAba = switch (aba) {
      1 => i['tipo'] == 'Filme',
      2 => i['tipo'] == 'Série',
      3 => i['tipo'] == 'Canal',
      4 => favoritos.value.contains(i['id']),
      _ => i['tipo'] != 'Canal',
    };
    final texto = '${i['titulo']} ${i['genero']}'.toLowerCase();
    return naAba && texto.contains(busca.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MEGA FLIX',
            style: TextStyle(color: dourado, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
              tooltip: 'Suporte WhatsApp',
              onPressed: () => abrir(suporte),
              icon: const Icon(Icons.support_agent)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            onChanged: (v) => setState(() => busca = v),
            decoration: const InputDecoration(
              hintText: 'Pesquisar...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: aCarregar
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: carregar,
                  child: ValueListenableBuilder(
                    valueListenable: favoritos,
                    builder: (context, _, __) => grelha(),
                  ),
                ),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: aba,
        onDestinationSelected: (v) => setState(() => aba = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.movie), label: 'Filmes'),
          NavigationDestination(icon: Icon(Icons.tv), label: 'Séries'),
          NavigationDestination(icon: Icon(Icons.live_tv), label: 'Ao Vivo'),
          NavigationDestination(icon: Icon(Icons.favorite), label: 'Favoritos'),
        ],
      ),
    );
  }

  Widget grelha() {
    final lista = itens.where(visivel).toList();
    if (lista.isEmpty) {
      return ListView(children: const [
        SizedBox(height: 80),
        Center(child: Text('Nada aqui. Puxa para baixo para atualizar.')),
      ]);
    }
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.7,
        crossAxisSpacing: 10,
        mainAxisSpacing: 14,
      ),
      itemCount: lista.length,
      itemBuilder: (context, n) {
        final i = lista[n];
        return GestureDetector(
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => Detalhes(i))),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Capa(i))),
                const SizedBox(height: 6),
                Text(i['titulo'],
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
        );
      },
    );
  }
}

class Detalhes extends StatelessWidget {
  const Detalhes(this.item, {super.key});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final canal = item['tipo'] == 'Canal';
    final info = [item['nota'], item['ano'], item['duracao'], item['genero']]
        .where((v) => '$v'.isNotEmpty)
        .join(' · ');
    return Scaffold(
      appBar: AppBar(title: Text(item['titulo'])),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AspectRatio(aspectRatio: 16 / 9, child: Capa(item)),
        const SizedBox(height: 16),
        Text(info, style: const TextStyle(color: dourado)),
        const SizedBox(height: 12),
        Text(item['desc'], style: const TextStyle(height: 1.5)),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () =>
              abrir('https://www.youtube.com/watch?v=${item['yt']}'),
          icon: const Icon(Icons.play_arrow),
          label: Text(canal ? 'Ver ao vivo' : 'Ver trailer'),
        ),
        ValueListenableBuilder(
          valueListenable: favoritos,
          builder: (context, favs, _) => TextButton.icon(
            onPressed: () => alternarFavorito(item['id']),
            icon: Icon(favs.contains(item['id'])
                ? Icons.favorite
                : Icons.favorite_border),
            label: const Text('Favorito'),
          ),
        ),
      ]),
    );
  }
}
