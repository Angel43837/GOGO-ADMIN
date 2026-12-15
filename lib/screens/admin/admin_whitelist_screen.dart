// White list de GOGO: personas que se apuntaron desde
// la página web (/registro/white-list) para tener acceso anticipado.
// Lee la tabla public.user_whitelist. Solo Admin puede leerla (RLS:
// policy user_whitelist_select_admin, is_admin()).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../theme/admin_theme.dart';

class AdminWhitelistScreen extends StatefulWidget {
  const AdminWhitelistScreen({super.key});
  @override
  State<AdminWhitelistScreen> createState() => _AdminWhitelistScreenState();
}

class _AdminWhitelistScreenState extends State<AdminWhitelistScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  String _filtro = '';
  String _zona = 'todas';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await Supabase.instance.client
          .from('user_whitelist')
          .select()
          .order('created_at', ascending: false);
      _rows = List<Map<String, dynamic>>.from(data);
    } catch (e) {
      _error = 'No se pudo cargar la lista: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _visibles {
    final q = _filtro.trim().toLowerCase();
    return _rows.where((r) {
      if (_zona != 'todas' && r['zona'] != _zona) return false;
      if (q.isEmpty) return true;
      return '${r['full_name']} ${r['email']} ${r['phone'] ?? ''}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  String _fecha(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    String p(int n) => n.toString().padLeft(2, '0');
    return '${p(d.day)}/${p(d.month)}/${d.year} ${p(d.hour)}:${p(d.minute)}';
  }

  void _verFicha(Map<String, dynamic> r) {
    final filas = <(String, dynamic)>[
      ('Nombre', r['full_name']),
      ('Correo', r['email']),
      ('Teléfono', r['phone']),
      ('Zona', r['zona']),
      ('Plataforma', r['platform']),
      ('Aceptó privacidad', _fecha(r['privacy_accepted_at'])),
      ('Se apuntó', _fecha(r['created_at'])),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AdminColors.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (etiqueta, valor) in filas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '$etiqueta: ${valor ?? '—'}',
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copiar correo'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '${r['email']}'));
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _copiarCorreos() {
    final correos = _visibles.map((r) => r['email']).join('\n');
    Clipboard.setData(ClipboardData(text: correos));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${_visibles.length} correos copiados')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibles = _visibles;
    return Scaffold(
      backgroundColor: AdminColors.bg,
      appBar: AppBar(
        title: Text('White list (${_rows.length})'),
        actions: [
          IconButton(
            tooltip: 'Copiar correos',
            icon: const Icon(Icons.copy_outlined),
            onPressed: visibles.isEmpty ? null : _copiarCorreos,
          ),
          IconButton(
            tooltip: 'Recargar',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nombre, correo o teléfono',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _filtro = v),
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButton<String>(
                  value: _zona,
                  items: const [
                    DropdownMenuItem(value: 'todas', child: Text('Todas')),
                    DropdownMenuItem(value: 'maravatio', child: Text('Maravatío')),
                    DropdownMenuItem(value: 'acambaro', child: Text('Acámbaro')),
                    DropdownMenuItem(value: 'morelia', child: Text('Morelia')),
                    DropdownMenuItem(value: 'otra', child: Text('Otra')),
                  ],
                  onChanged: (v) => setState(() => _zona = v ?? 'todas'),
                ),
              ],
            ),
          ),
          Expanded(child: _body(visibles)),
        ],
      ),
    );
  }

  Widget _body(List<Map<String, dynamic>> visibles) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    if (visibles.isEmpty) {
      return const Center(child: Text('Nadie en la lista con ese filtro.'));
    }
    return ListView.separated(
      itemCount: visibles.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final r = visibles[i];
        final telefono = r['phone'] as String?;
        return ListTile(
          onTap: () => _verFicha(r),
          title: Text('${r['full_name']}'),
          subtitle: Text(
            [
              '${r['email']}',
              if (telefono != null && telefono.isNotEmpty) telefono,
              '${r['zona']} · ${r['platform']}',
            ].join('\n'),
          ),
          isThreeLine: true,
          trailing: Text(_fecha(r['created_at']),
              style: const TextStyle(fontSize: 11)),
        );
      },
    );
  }
}
