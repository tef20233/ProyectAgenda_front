import 'dart:convert';

import 'package:electiva_movil/core/network/api_client.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:flutter/material.dart';

class ApiExplorerPage extends StatefulWidget {
  const ApiExplorerPage({super.key});

  @override
  State<ApiExplorerPage> createState() => _ApiExplorerPageState();
}

class _ApiExplorerPageState extends State<ApiExplorerPage> {
  final TextEditingController _pathController = TextEditingController(
    text: '/',
  );
  bool _isLoading = false;
  int? _statusCode;
  String _responseBody = '';
  String? _error;

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _makeGetRequest() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _statusCode = null;
      _responseBody = '';
    });

    try {
      final response = await ApiClient.instance.get(
        _normalizePath(_pathController.text),
      );

      setState(() {
        _statusCode = response.statusCode;
        _responseBody = _formatResponse(response.data);
      });
    } on ApiException catch (error) {
      setState(() {
        _error = error.toString();
      });
    } catch (error) {
      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _normalizePath(String path) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return '/';
    }
    if (trimmed.startsWith('/')) {
      return trimmed;
    }
    return '/$trimmed';
  }

  String _formatResponse(dynamic data) {
    if (data == null) {
      return 'Respuesta vacia';
    }

    if (data is String) {
      try {
        final parsed = jsonDecode(data);
        return const JsonEncoder.withIndent('  ').convert(parsed);
      } catch (_) {
        return data;
      }
    }

    if (data is Map<String, dynamic> || data is List<dynamic>) {
      return const JsonEncoder.withIndent('  ').convert(data);
    }

    return data.toString();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Explorador API'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Base URL activa',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        ApiClient.instance.baseUrl,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tip: en LDPlayer usa 10.0.2.2 o la IP LAN de tu PC, no localhost.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _pathController,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Path (ej: /health o /api/users)',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _isLoading ? null : _makeGetRequest,
                icon: _isLoading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download),
                label: Text(_isLoading ? 'Consultando...' : 'Hacer GET'),
              ),
              const SizedBox(height: 16),
              if (_statusCode != null)
                Text(
                  'Status: $_statusCode',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if (_error != null)
                Text(
                  _error!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD7DEE1)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        _responseBody.isEmpty
                            ? 'Aun no hay respuesta.'
                            : _responseBody,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}