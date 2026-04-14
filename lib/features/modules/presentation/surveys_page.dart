import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';

class SurveysPage extends StatefulWidget {
  const SurveysPage({
    super.key,
    required this.service,
    required this.canCreate,
    required this.canRead,
    required this.canRespond,
    required this.canReadResponses,
  });

  final ModulesService service;
  final bool canCreate;
  final bool canRead;
  final bool canRespond;
  final bool canReadResponses;

  @override
  State<SurveysPage> createState() => _SurveysPageState();
}

class _SurveysPageState extends State<SurveysPage> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _surveys = const [];
  List<Map<String, dynamic>> _responses = const [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final surveysResult = widget.canRead
          ? await widget.service.getSurveys(all: true)
          : PagedResult(
              items: const [],
              page: 1,
              limit: 10,
              total: 0,
              totalPages: 1,
              message: 'Sin permisos',
            );
      final responsesResult = widget.canReadResponses
          ? await widget.service.getSurveyResponses(all: true)
          : PagedResult(
              items: const [],
              page: 1,
              limit: 10,
              total: 0,
              totalPages: 1,
              message: 'Sin permisos',
            );
      setState(() {
        _surveys = surveysResult.items;
        _responses = responsesResult.items;
      });
    } catch (error) {
      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _createSurvey() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final eventIdController = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Crear encuesta'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Título de encuesta',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Título obligatorio'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: eventIdController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Event ID',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => int.tryParse((value ?? '').trim()) == null
                      ? 'Event ID inválido'
                      : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                try {
                  await widget.service.createSurvey(
                    titleSurvey: titleController.text.trim(),
                    eventId: int.parse(eventIdController.text.trim()),
                  );
                  if (context.mounted) {
                    showInfoSnackBar(context, 'Encuesta creada');
                    Navigator.of(context).pop(true);
                  }
                } on ApiException catch (error) {
                  if (context.mounted) {
                    showInfoSnackBar(context, error.message);
                  }
                } catch (error) {
                  if (context.mounted) {
                    showInfoSnackBar(context, error.toString());
                  }
                }
              },
              child: const Text('Crear'),
            ),
          ],
        );
      },
    );
    if (created == true) {
      await _load();
    }
  }

  Future<void> _respondSurvey() async {
    final formKey = GlobalKey<FormState>();
    final surveyIdController = TextEditingController();
    final commentController = TextEditingController();
    int stars = 5;
    final created = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: const Text('Responder encuesta'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: surveyIdController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Survey ID',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) => int.tryParse((value ?? '').trim()) == null
                          ? 'Survey ID inválido'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: stars,
                      decoration: const InputDecoration(
                        labelText: 'Estrellas',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('1')),
                        DropdownMenuItem(value: 2, child: Text('2')),
                        DropdownMenuItem(value: 3, child: Text('3')),
                        DropdownMenuItem(value: 4, child: Text('4')),
                        DropdownMenuItem(value: 5, child: Text('5')),
                      ],
                      onChanged: (value) {
                        setModalState(() {
                          stars = value ?? 5;
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: commentController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Comentario (opcional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) {
                      return;
                    }
                    try {
                      await widget.service.createSurveyResponse(
                        surveyId: int.parse(surveyIdController.text.trim()),
                        stars: stars,
                        comment: commentController.text.trim(),
                      );
                      if (context.mounted) {
                        showInfoSnackBar(context, 'Respuesta enviada');
                        Navigator.of(context).pop(true);
                      }
                    } on ApiException catch (error) {
                      if (context.mounted) {
                        showInfoSnackBar(context, error.message);
                      }
                    } catch (error) {
                      if (context.mounted) {
                        showInfoSnackBar(context, error.toString());
                      }
                    }
                  },
                  child: const Text('Responder'),
                ),
              ],
            );
          },
        );
      },
    );
    if (created == true) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Surveys'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Encuestas'),
            Tab(text: 'Respuestas'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.canCreate)
                  FilledButton.icon(
                    onPressed: _createSurvey,
                    icon: const Icon(Icons.add),
                    label: const Text('Crear encuesta'),
                  ),
                if (widget.canRespond)
                  OutlinedButton.icon(
                    onPressed: _respondSurvey,
                    icon: const Icon(Icons.rate_review_outlined),
                    label: const Text('Responder'),
                  ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null && isNotFoundState(_error))
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: ModuleNotFoundState(
                    title: 'Encuestas no disponibles',
                    description:
                        'La consulta de encuestas o respuestas devolvió 404 en el backend.',
                    onRetry: _load,
                  ),
                ),
              ),
            )
          else ...[
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ErrorBanner(message: _error!),
              ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _SurveysList(
                    canRead: widget.canRead,
                    surveys: _surveys,
                  ),
                  _SurveyResponsesList(
                    canReadResponses: widget.canReadResponses,
                    responses: _responses,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SurveysList extends StatelessWidget {
  const _SurveysList({
    required this.canRead,
    required this.surveys,
  });

  final bool canRead;
  final List<Map<String, dynamic>> surveys;

  @override
  Widget build(BuildContext context) {
    if (!canRead) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No tienes permiso para listar encuestas.'),
        ),
      );
    }
    if (surveys.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No hay encuestas disponibles.'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final item = surveys[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['titleSurvey']?.toString() ?? '--',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text('Survey ID: ${item['id'] ?? '--'}'),
                Text('Event ID: ${item['eventId'] ?? '--'}'),
                Text('Status: ${item['status'] ?? '--'}'),
              ],
            ),
          ),
        );
      },
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemCount: surveys.length,
    );
  }
}

class _SurveyResponsesList extends StatelessWidget {
  const _SurveyResponsesList({
    required this.canReadResponses,
    required this.responses,
  });

  final bool canReadResponses;
  final List<Map<String, dynamic>> responses;

  @override
  Widget build(BuildContext context) {
    if (!canReadResponses) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No tienes permiso para ver respuestas.'),
        ),
      );
    }
    if (responses.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No hay respuestas registradas.'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final item = responses[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Respuesta #${item['id'] ?? '--'}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text('Survey ID: ${item['surveyId'] ?? '--'}'),
                Text('Stars: ${item['stars'] ?? '--'}'),
                Text('Comment: ${item['comment'] ?? '--'}'),
                Text('User ID: ${item['userId'] ?? '--'}'),
              ],
            ),
          ),
        );
      },
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemCount: responses.length,
    );
  }
}
