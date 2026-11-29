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
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Banner Card with rich vibrant colors
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1B5E20), Color(0xFF00796B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1B5E20).withOpacity(0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.psychology_rounded,
                        size: 38,
                        color: Color(0xFFF9A825),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'AI Farm Machinery Advisor',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(Icons.auto_awesome, color: Color(0xFFF9A825), size: 16),
                            ],
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Optimizes machinery selection based on crop acreage, soil conditions, and operational urgency.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Question 1: Crop Type
              _buildSelectionCard(
                title: '1. What crop are you cultivating?',
                icon: Icons.grass,
                iconColor: const Color(0xFF2E7D32),
                child: DropdownButtonFormField<String>(
                  value: _selectedCrop,
                  decoration: _inputDecoration(),
                  items: AiAdvisorService.cropTypes.map((crop) {
                    return DropdownMenuItem(value: crop, child: Text(crop, style: const TextStyle(fontWeight: FontWeight.w600)));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedCrop = val);
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Question 2: Farm Size
              _buildSelectionCard(
                title: '2. What is the total size of your land?',
                icon: Icons.landscape,
                iconColor: const Color(0xFFF57F17),
                child: DropdownButtonFormField<String>(
                  value: _selectedSize,
                  decoration: _inputDecoration(),
                  items: AiAdvisorService.farmSizes.map((size) {
                    return DropdownMenuItem(value: size, child: Text(size, style: const TextStyle(fontWeight: FontWeight.w600)));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedSize = val);
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Question 3: Task
              _buildSelectionCard(
                title: '3. What operation do you need to perform?',
                icon: Icons.build_circle,
                iconColor: const Color(0xFF0288D1),
                child: DropdownButtonFormField<String>(
                  value: _selectedTask,
                  decoration: _inputDecoration(),
                  items: AiAdvisorService.farmTasks.map((task) {
                    return DropdownMenuItem(value: task, child: Text(task, style: const TextStyle(fontWeight: FontWeight.w600)));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedTask = val);
                  },
                ),
              ),
              const SizedBox(height: 20),

              // Get Recommendation Button
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isAnalyzing ? null : _getRecommendation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 3,
                  ),
                  icon: _isAnalyzing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome, color: Color(0xFFF9A825)),
                  label: Text(
                    _isAnalyzing ? 'Analyzing Machinery Requirements...' : 'Compute AI Recommendation',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Recommendation Result Card
              if (_recommendation != null) ...[
                _buildResultCard(_recommendation!),
                const SizedBox(height: 24),
              ],
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      filled: true,
      fillColor: const Color(0xFFF9FBF8),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF1B5E20), width: 1.5),
      ),
    );
  }

  Widget _buildSelectionCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Widget child,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: iconColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(AiRecommendation rec) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFF9A825), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Badge Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B5E20),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.star, color: Color(0xFFF9A825), size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '${rec.matchPercentage}% AI Match',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Chip(
                  label: Text(
                    rec.equipmentCategory,
                    style: const TextStyle(
                      color: Color(0xFF1B5E20),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  backgroundColor: const Color(0xFFE8F5E9),
                  padding: EdgeInsets.zero,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Machine Title
            Text(
              rec.recommendedEquipment,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1B5E20),
              ),
            ),
            const SizedBox(height: 10),

            // Explanation
            Text(
              rec.explanation,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[800],
                height: 1.4,
              ),
            ),
            const Divider(height: 24),

            // Estimates Grid
            Row(
              children: [
                Expanded(
                  child: _buildEstimateItem(
                    label: 'Estimated Work Time',
                    value: rec.estimatedDuration,
                    icon: Icons.timer,
                    iconColor: const Color(0xFF0288D1),
                  ),
                ),
                Container(width: 1, height: 40, color: Colors.grey[300]),
                Expanded(
                  child: _buildEstimateItem(
                    label: 'Estimated Rent Rate',
                    value: rec.estimatedCostRange,
                    icon: Icons.payments,
                    iconColor: const Color(0xFF2E7D32),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),

            // Notice: Pay cash before taking machinery
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF9A825).withOpacity(0.5)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Color(0xFFF57F17)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Payment Rule: Pay cash before taking machinery directly to the owner.',
                      style: TextStyle(fontSize: 11.5, color: Colors.black87, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Farming Tips
            const Text(
              'Agronomy & Machine Operation Tips:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1B5E20),
              ),
            ),
            const SizedBox(height: 8),
            ...rec.farmingTips.map((tip) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: Color(0xFF2E7D32),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tip,
                        style: TextStyle(fontSize: 13, color: Colors.grey[800]),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),

            // Button to Search/Filter this Equipment
            if (widget.onSearchCategory != null) ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () => widget.onSearchCategory!(rec.equipmentCategory),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.search),
                  label: Text(
                    'Search & Rent Available ${rec.equipmentCategory}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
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
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 22),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
