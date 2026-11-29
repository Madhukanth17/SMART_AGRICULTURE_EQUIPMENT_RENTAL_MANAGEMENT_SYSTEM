import 'package:flutter/material.dart';
import '../../services/ai_advisor_service.dart';

class AiAdvisorScreen extends StatefulWidget {
  final Function(String category)? onSearchCategory;

  const AiAdvisorScreen({
    Key? key,
    this.onSearchCategory,
  }) : super(key: key);

  @override
  State<AiAdvisorScreen> createState() => _AiAdvisorScreenState();
}

class _AiAdvisorScreenState extends State<AiAdvisorScreen> {
  String _selectedCrop = AiAdvisorService.cropTypes.first;
  String _selectedSize = AiAdvisorService.farmSizes.first;
  String _selectedTask = AiAdvisorService.farmTasks.first;

  bool _isAnalyzing = false;
  AiRecommendation? _recommendation;

  void _getRecommendation() {
    setState(() => _isAnalyzing = true);

    // Short simulated AI processing delay for realistic user experience
    Future.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      setState(() {
        _recommendation = AiAdvisorService.recommendEquipment(
          crop: _selectedCrop,
          farmSize: _selectedSize,
          task: _selectedTask,
        );
        _isAnalyzing = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 740;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isWide ? 960 : 560),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 20 : 12,
                vertical: isWide ? 14 : 10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Compact Header Banner
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1B5E20), Color(0xFF00796B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.psychology_rounded,
                            size: 24,
                            color: Color(0xFFF9A825),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AI Farm Machinery Advisor',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                'Select crop, land size, and operation for an instant equipment match',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Single Compact Input Card
                  Card(
                    elevation: 1.5,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildCropField()),
                                const SizedBox(width: 12),
                                Expanded(child: _buildSizeField()),
                                const SizedBox(width: 12),
                                Expanded(child: _buildTaskField()),
                              ],
                            )
                          else ...[
                            _buildCropField(),
                            const SizedBox(height: 10),
                            _buildSizeField(),
                            const SizedBox(height: 10),
                            _buildTaskField(),
                          ],
                          const SizedBox(height: 14),
                          SizedBox(
                            height: 44,
                            child: ElevatedButton.icon(
                              onPressed: _isAnalyzing ? null : _getRecommendation,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1B5E20),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 1.5,
                              ),
                              icon: _isAnalyzing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                    )
                                  : const Icon(Icons.auto_awesome, color: Color(0xFFF9A825), size: 18),
                              label: Text(
                                _isAnalyzing ? 'Analyzing Requirements...' : 'Compute AI Recommendation',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_recommendation != null) ...[
                    const SizedBox(height: 12),
                    _buildResultCard(_recommendation!, isWide: isWide),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCropField() {
    return _buildCompactField(
      label: '1. Crop Type',
      icon: Icons.grass,
      iconColor: const Color(0xFF2E7D32),
      child: DropdownButtonFormField<String>(
        initialValue: _selectedCrop,
        isExpanded: true,
        decoration: _inputDecoration(),
        items: AiAdvisorService.cropTypes.map((crop) {
          return DropdownMenuItem(
            value: crop,
            child: Text(crop, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          );
        }).toList(),
        onChanged: (val) {
          if (val != null) setState(() => _selectedCrop = val);
        },
      ),
    );
  }

  Widget _buildSizeField() {
    return _buildCompactField(
      label: '2. Land Size',
      icon: Icons.landscape,
      iconColor: const Color(0xFFF57F17),
      child: DropdownButtonFormField<String>(
        initialValue: _selectedSize,
        isExpanded: true,
        decoration: _inputDecoration(),
        items: AiAdvisorService.farmSizes.map((size) {
          return DropdownMenuItem(
            value: size,
            child: Text(size, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          );
        }).toList(),
        onChanged: (val) {
          if (val != null) setState(() => _selectedSize = val);
        },
      ),
    );
  }

  Widget _buildTaskField() {
    return _buildCompactField(
      label: '3. Farm Operation',
      icon: Icons.build_circle,
      iconColor: const Color(0xFF0288D1),
      child: DropdownButtonFormField<String>(
        initialValue: _selectedTask,
        isExpanded: true,
        decoration: _inputDecoration(),
        items: AiAdvisorService.farmTasks.map((task) {
          return DropdownMenuItem(
            value: task,
            child: Text(task, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          );
        }).toList(),
        onChanged: (val) {
          if (val != null) setState(() => _selectedTask = val);
        },
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      filled: true,
      fillColor: const Color(0xFFF9FBF8),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(10)),
        borderSide: BorderSide(color: Color(0xFF1B5E20), width: 1.5),
      ),
    );
  }

  Widget _buildCompactField({
    required String label,
    required IconData icon,
    required Color iconColor,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: iconColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        child,
      ],
    );
  }

  Widget _buildResultCard(AiRecommendation rec, {required bool isWide}) {
    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFF9A825), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B5E20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star, color: Color(0xFFF9A825), size: 13),
                      const SizedBox(width: 4),
                      Text(
                        '${rec.matchPercentage}% AI Match',
                        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    rec.equipmentCategory,
                    style: const TextStyle(color: Color(0xFF1B5E20), fontWeight: FontWeight.bold, fontSize: 11.5),
                  ),
                ),
                const Spacer(),
                if (isWide)
                  Text(
                    '${rec.estimatedDuration} • ${rec.estimatedCostRange}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              rec.recommendedEquipment,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
            ),
            const SizedBox(height: 4),
            Text(
              rec.explanation,
              style: TextStyle(fontSize: 12.5, color: Colors.grey[800], height: 1.35),
            ),
            if (!isWide) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildEstimateItem(
                      label: 'Work Time',
                      value: rec.estimatedDuration,
                      icon: Icons.timer,
                      iconColor: const Color(0xFF0288D1),
                    ),
                  ),
                  Container(width: 1, height: 28, color: Colors.grey[300]),
                  Expanded(
                    child: _buildEstimateItem(
                      label: 'Est. Rent',
                      value: rec.estimatedCostRange,
                      icon: Icons.payments,
                      iconColor: const Color(0xFF2E7D32),
                    ),
                  ),
                ],
              ),
            ],
            const Divider(height: 16),
            ...rec.farmingTips.take(2).map((tip) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF2E7D32)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(tip, style: TextStyle(fontSize: 12, color: Colors.grey[800])),
                    ),
                  ],
                ),
              );
            }),
            if (widget.onSearchCategory != null) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: ElevatedButton.icon(
                  onPressed: () => widget.onSearchCategory!(rec.equipmentCategory),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.search, size: 17),
                  label: Text(
                    'Find Available ${rec.equipmentCategory}',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEstimateItem({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: iconColor, size: 16),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[600])),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
