import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/services/localpro_api_service.dart';
import 'best_matches_screen.dart';

class AiProblemDescriptionScreen extends StatefulWidget {
  const AiProblemDescriptionScreen({super.key});

  @override
  State<AiProblemDescriptionScreen> createState() => _AiProblemDescriptionScreenState();
}

class _AiProblemDescriptionScreenState extends State<AiProblemDescriptionScreen> {
  final TextEditingController _promptController = TextEditingController();
  bool _isListening = false;

  final List<String> _suggestedTags = [
    'Leaking sink',
    'Fan not working',
    'AC not cooling',
    'House cleaning',
    'Short circuit in socket',
  ];

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  void _onAnalyzePressed() async {
    final text = _promptController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter or record a problem description.')),
      );
      return;
    }

    final apiService = context.read<LocalProApiService>();
    final analysis = await apiService.classifyProblem(text);

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BestMatchesScreen(
            category: analysis.category,
            problemPrompt: text,
            analysisResult: analysis,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final apiService = context.watch<LocalProApiService>();

    return Scaffold(
      backgroundColor: LocalProColors.surface,
      appBar: AppBar(
        title: const Text('AI Help'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'What do you need help with?',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: LocalProColors.onSurface,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.auto_awesome, color: LocalProColors.primary, size: 28),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Describe your problem in your own words or record voice.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: LocalProColors.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 24),

              // Text Input Box with Bottom Action Row
              Container(
                decoration: BoxDecoration(
                  color: LocalProColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(LocalProRadii.lg),
                  border: Border.all(color: LocalProColors.outlineVariant),
                  boxShadow: LocalProShadows.card,
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _promptController,
                      maxLines: 7,
                      style: Theme.of(context).textTheme.bodyLarge,
                      decoration: const InputDecoration(
                        hintText: 'e.g., My AC is running but the room is not getting cold.',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.all(16),
                      ),
                    ),
                    const Divider(height: 1, color: LocalProColors.surfaceContainerHighest),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: _isListening
                                  ? LocalProColors.errorContainer
                                  : LocalProColors.surfaceContainerLow,
                            ),
                            icon: Icon(
                              _isListening ? Icons.mic : Icons.mic_none,
                              color: _isListening ? LocalProColors.error : LocalProColors.onSurfaceVariant,
                            ),
                            onPressed: () {
                              setState(() {
                                _isListening = !_isListening;
                                if (_isListening) {
                                  _promptController.text = 'Water leakage near sink drain pipe.';
                                }
                              });
                            },
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: LocalProColors.surfaceContainerLow,
                            ),
                            icon: const Icon(Icons.photo_camera, color: LocalProColors.onSurfaceVariant),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Photo attached to diagnosis.')),
                              );
                            },
                          ),
                          const Spacer(),
                          Text(
                            '${_promptController.text.length} chars',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: LocalProColors.outline,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Suggested Tags
              Text(
                'SUGGESTED',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.bold,
                      color: LocalProColors.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _suggestedTags.map((tag) {
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _promptController.text = tag;
                      });
                    },
                    borderRadius: BorderRadius.circular(LocalProRadii.pill),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: LocalProColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(LocalProRadii.pill),
                        border: Border.all(color: LocalProColors.outlineVariant),
                      ),
                      child: Text(
                        tag,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: LocalProColors.onSurfaceVariant,
                            ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 36),

              // Primary Action: Analyze My Problem
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0B1953),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.auto_awesome, color: Color(0xFF38BDF8), size: 20),
                  label: const Text(
                    'Analyze My Problem',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  onPressed: apiService.isLoading ? null : _onAnalyzePressed,
                ),
              ),
              const SizedBox(height: 14),

              // Secondary Action: Manual Selection
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const BestMatchesScreen(category: 'Plumbing'),
                      ),
                    );
                  },
                  child: const Text('Select Service Manually'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
