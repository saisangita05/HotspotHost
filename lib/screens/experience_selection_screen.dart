import 'dart:developer';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hotspot_hots/screens/onboarding_question_screen.dart';
import 'package:hotspot_hots/utils/text_styles.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../services/api_services.dart';
import '../widgets/stamp_clipper.dart';

class ExperienceSelectionScreen extends StatefulWidget {
  const ExperienceSelectionScreen({super.key});

  @override
  State<ExperienceSelectionScreen> createState() => _ExperienceSelectionScreenState();
}

class _ExperienceSelectionScreenState extends State<ExperienceSelectionScreen> {
  final ApiService _apiService = ApiService();
  List<dynamic> experiences = [];
  Set<int> selectedIds = {};
  bool isLoading = true;
  final TextEditingController descriptionController = TextEditingController();
  FocusNode descriptionFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    fetchExperiences();
    descriptionFocusNode.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    descriptionFocusNode.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> fetchExperiences() async {
    try {
      final data = await _apiService.getExperiences();
      setState(() {
        experiences = data;
        isLoading = false;
      });
    } catch (e) {
      log('Error fetching experiences: $e');
      setState(() => isLoading = false);
    }
  }

  void toggleSelection(int id) {
    setState(() {
      if (selectedIds.contains(id)) {
        selectedIds.remove(id);
      } else {
        selectedIds.add(id);
      }
    });
  }

  void onNext() {
    Navigator.push(context, MaterialPageRoute(builder: (context) => const OnboardingQuestionScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: SizedBox(
                        height: 24,
                        child: CustomPaint(painter: _WaveProgressPainter(progress: 0.33), size: const Size(double.infinity, 24)),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
               SizedBox(height: descriptionFocusNode.hasFocus ? 50 : 150),
              const Text("01", style: TextStyle(color: Colors.grey, fontSize: 14)),
              const SizedBox(height: 8),
               AnimatedDefaultTextStyle(  duration: const Duration(milliseconds: 600),
                 curve: Curves.easeInOut,
                 style: descriptionFocusNode.hasFocus  ? TextStyles.BODY_B2_REGULAR :  TextStyles.HEADING_H2_BOLD,
                 child: Text(
                   "What kind of hotspots do you want to host?",
                 ),),
              const SizedBox(height: 20),

              // 🖼 Experience Cards
              if (isLoading)
                const Center(child: CircularProgressIndicator(color: Colors.white))
              else
                if (experiences.isEmpty)
                  const Center(
                    child: Text("No experiences found.", style: TextStyle(color: Colors.white70)),
                  )
                else
                  SizedBox(
                    height: 130,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: experiences.length,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      itemBuilder: (context, index) {
                        final experience = experiences[index];
                        final isSelected = selectedIds.contains(experience['id']);

                        final rotations = [-3.0, 3.0, 0.0];
                        final rotationDeg = rotations[index % rotations.length];
                        final rotationRad = rotationDeg * (math.pi / 180);
                        final yOffset = (index % 3 == 1) ? 6.0 : (index % 3 == 2 ? 3.0 : 8.0); // soft scattered look

                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0),
                          child: Transform.translate(
                            offset: Offset(0, yOffset),
                            child: Transform.rotate(
                              angle: rotationRad,
                              child: GestureDetector(
                                onTap: () => toggleSelection(experience['id']),
                                child: ClipPath(
                                  clipper: StampClipper(),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    width: 96,
                                    height: 96,
                                    decoration: BoxDecoration(
                                      color: Colors.grey[850],
                                      image: DecorationImage(
                                        image: NetworkImage(experience['image_url']),
                                        fit: BoxFit.cover,
                                        colorFilter: isSelected ? null : const ColorFilter.mode(Colors.grey, BlendMode.saturation),
                                      ),
                                      border: Border.all(color: isSelected ? const Color(0xFF9196FF) : Colors.white.withOpacity(0.8), width: 1.6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              const SizedBox(height: 30),

              TextField(
                controller: descriptionController,
                maxLines:  descriptionFocusNode.hasFocus ? 2 : 6,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: "/ Describe your perfect hotspot",
                  hintStyle: TextStyle(color: Colors.grey[500]),
                  filled: true,
                  fillColor: Colors.grey[900],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                ),
                focusNode: descriptionFocusNode,
              ),

              const Spacer(),

              // 🔘 Next Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: selectedIds.isNotEmpty ? Colors.white.withOpacity(0.1) : Colors.grey[900],
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: selectedIds.isEmpty ? null : onNext,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text("Next", style: TextStyle(color: Colors.white, fontSize: 16)),
                      SizedBox(width: 8),
                      Icon(LucideIcons.arrowBigRightDash, size: 16, color: Colors.white),
                    ],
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

/// 🌊 Custom curved progress line painter
class _WaveProgressPainter extends CustomPainter {
  final double progress;

  _WaveProgressPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final wavePaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final bluePaint = Paint()
      ..color =
      const Color(0xFF9196FF) // #9196FF color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;

    final path = Path();
    const double amplitude = 4.0;
    const double wavelength = 16.0;
    final double centerY = size.height / 2;

    // build full wave path
    for (double x = 0; x <= size.width; x += 1) {
      final double y = centerY + amplitude * math.sin((x / wavelength) * 2 * math.pi);
      if (x == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    // Draw faded full wave
    canvas.drawPath(path, wavePaint);

    // Draw progress portion
    final progressWidth = size.width * progress;
    final progressPath = Path();
    for (double x = 0; x <= progressWidth; x += 1) {
      final double y = centerY + amplitude * math.sin((x / wavelength) * 2 * math.pi);
      if (x == 0) {
        progressPath.moveTo(x, y);
      } else {
        progressPath.lineTo(x, y);
      }
    }

    canvas.drawPath(progressPath, bluePaint);
  }

  @override
  bool shouldRepaint(covariant _WaveProgressPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
