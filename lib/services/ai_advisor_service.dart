class AiRecommendation {
  final String recommendedEquipment;
  final String equipmentCategory; // Matches filter chips: Tractor, Harvester, Rotavator, Cultivator, Seed Drill, Pesticide Sprayer
  final int matchPercentage;
  final String explanation;
  final String estimatedDuration;
  final String estimatedCostRange;
  final List<String> farmingTips;

  AiRecommendation({
    required this.recommendedEquipment,
    required this.equipmentCategory,
    required this.matchPercentage,
    required this.explanation,
    required this.estimatedDuration,
    required this.estimatedCostRange,
    required this.farmingTips,
  });
}

class AiAdvisorService {
  static const List<String> cropTypes = [
    'Paddy (Rice)',
    'Wheat',
    'Sugarcane',
    'Cotton',
    'Maize',
    'Vegetables',
  ];

  static const List<String> farmSizes = [
    '1 - 5 Acres (Small Farm)',
    '5 - 10 Acres (Medium Farm)',
    '10 - 20 Acres (Large Farm)',
    '20+ Acres (Commercial Farm)',
  ];

  static const List<String> farmTasks = [
    'Plowing & Land Prep',
    'Sowing & Planting',
    'Pesticide & Fertilizer Spraying',
    'Harvesting & Threshing',
  ];

  /// Core rule-based AI recommendation logic
  static AiRecommendation recommendEquipment({
    required String crop,
    required String farmSize,
    required String task,
  }) {
    final bool isSmall = farmSize.startsWith('1 - 5');
    final bool isLarge = farmSize.startsWith('10 - 20') || farmSize.startsWith('20+');

    // 1. HARVESTING
    if (task.contains('Harvesting')) {
      if (crop.contains('Paddy') || crop.contains('Wheat')) {
        return AiRecommendation(
          recommendedEquipment: isSmall ? 'Mini Multi-Crop Harvester' : 'Self-Propelled Combine Harvester',
          equipmentCategory: 'Harvester',
          matchPercentage: 97,
          explanation:
              'For $crop harvesting on $farmSize, a combine harvester provides simultaneous cutting, threshing, and cleaning in a single pass. This reduces grain loss under 2% and cuts labor costs by 80%.',
          estimatedDuration: isSmall ? '4 - 6 Hours' : '1 - 2 Days',
          estimatedCostRange: isSmall ? '₹2,500 - ₹3,500 / acre' : '₹2,200 - ₹3,000 / acre',
          farmingTips: [
            'Harvest when grain moisture is between 18% to 22% for minimum breakage.',
            'Ensure early morning or late afternoon harvesting to prevent grain shattering.',
            'Check straw chopper attachments to manage crop residue sustainably.',
          ],
        );
      } else if (crop.contains('Sugarcane')) {
        return AiRecommendation(
          recommendedEquipment: 'Heavy Duty 55 HP Tractor with Cane Loader',
          equipmentCategory: 'Tractor',
          matchPercentage: 94,
          explanation:
              'Sugarcane stalks require heavy tractor hauling power. A 55+ HP tractor paired with a hydraulic trolley enables prompt field clearing and sugar mill delivery.',
          estimatedDuration: isSmall ? '1 Day' : '2 - 4 Days',
          estimatedCostRange: '₹2,000 - ₹2,800 / day',
          farmingTips: [
            'Cut stalks flush with ground level to maximize sugar recovery.',
            'Avoid field compaction by operating during dry soil conditions.',
          ],
        );
      } else {
        return AiRecommendation(
          recommendedEquipment: 'Multi-Crop Thresher & Tractor Unit',
          equipmentCategory: 'Tractor',
          matchPercentage: 92,
          explanation:
              'A standard PTO-driven tractor thresher handles $crop swiftly with high grain output and clean separation.',
          estimatedDuration: isSmall ? '4 - 8 Hours' : '1 - 2 Days',
          estimatedCostRange: '₹1,500 - ₹2,200 / day',
          farmingTips: [
            'Dry harvested crop for 2 days before feeding into thresher.',
            'Adjust drum speed based on crop moisture.',
          ],
        );
      }
    }

    // 2. PLOWING & LAND PREPARATION
    if (task.contains('Plowing')) {
      if (crop.contains('Paddy')) {
        return AiRecommendation(
          recommendedEquipment: 'Rotavator with Puddling Wheels',
          equipmentCategory: 'Rotavator',
          matchPercentage: 98,
          explanation:
              'Paddy requires deep puddling and uniform soil pulverization to retain water. A rotavator pulverizes wet soil in just two passes compared to four passes with a conventional disc plow.',
          estimatedDuration: isSmall ? '4 - 6 Hours' : '1 - 2 Days',
          estimatedCostRange: '₹1,200 - ₹1,800 / day',
          farmingTips: [
            'Flood the field with 5-7 cm of standing water before operating the rotavator.',
            'Operate at 540 PTO RPM for fine mud slurry creation.',
            'Allow the puddled field to settle for 24-48 hours before transplanting.',
          ],
        );
      } else if (crop.contains('Vegetables') && isSmall) {
        return AiRecommendation(
          recommendedEquipment: 'Rotavator & Bed Maker',
          equipmentCategory: 'Rotavator',
          matchPercentage: 96,
          explanation:
              'Vegetable beds need crumbly, aerated topsoil. A rotavator churns weeds into natural compost and creates ideal raised nursery beds.',
          estimatedDuration: '3 - 5 Hours',
          estimatedCostRange: '₹1,000 - ₹1,500 / day',
          farmingTips: [
            'Incorporate well-rotted farmyard manure before rotavator churning.',
            'Avoid operating in overly wet soil to prevent clod formation.',
          ],
        );
      } else if (isLarge) {
        return AiRecommendation(
          recommendedEquipment: '55 HP 4WD Tractor with Reversible MB Plow',
          equipmentCategory: 'Tractor',
          matchPercentage: 95,
          explanation:
              'For $farmSize land preparation under $crop, a 55 HP 4WD tractor breaks deep hardpan layers up to 12 inches, enhancing root aeration and moisture storage.',
          estimatedDuration: '2 - 3 Days',
          estimatedCostRange: '₹2,200 - ₹3,000 / day',
          farmingTips: [
            'Plow along field contours to conserve soil moisture.',
            'Follow with a secondary cultivator pass to level the soil surface.',
          ],
        );
      } else {
        return AiRecommendation(
          recommendedEquipment: '9-Tyne Spring Loaded Cultivator',
          equipmentCategory: 'Cultivator',
          matchPercentage: 94,
          explanation:
              'The 9-tyne cultivator is ideal for preparing seedbeds for $crop on $farmSize. It uproots stubble, loosens soil efficiently, and conserves tractor diesel.',
          estimatedDuration: isSmall ? '3 - 5 Hours' : '1 Day',
          estimatedCostRange: '₹800 - ₹1,200 / day',
          farmingTips: [
            'Maintain uniform tractor speed in 2nd Low gear for even depth.',
            'Cross-cultivate diagonally for complete weed eradication.',
          ],
        );
      }
    }

    // 3. SOWING & PLANTING
    if (task.contains('Sowing')) {
      if (crop.contains('Wheat') || crop.contains('Maize')) {
        return AiRecommendation(
          recommendedEquipment: 'Automatic Multi-Crop Seed Drill with Fertilizer Box',
          equipmentCategory: 'Seed Drill',
          matchPercentage: 98,
          explanation:
              'The automatic seed drill places seed and basal fertilizer simultaneously at precise row spacing and uniform 5 cm depth. This improves germination rates by 25% and saves seed quantity.',
          estimatedDuration: isSmall ? '3 - 5 Hours' : '1 - 2 Days',
          estimatedCostRange: '₹1,000 - ₹1,600 / day',
          farmingTips: [
            'Calibrate seed drop rate and fertilizer flute roller before starting.',
            'Ensure field soil has ideal crumb moisture (Vapsa condition).',
            'Maintain 20 cm inter-row distance for wheat and 45-60 cm for maize.',
          ],
        );
      } else if (crop.contains('Paddy')) {
        return AiRecommendation(
          recommendedEquipment: '4-Row Ride-on Paddy Transplanter',
          equipmentCategory: 'Tractor',
          matchPercentage: 93,
          explanation:
              'Mechanical paddy transplanter eliminates backbreaking manual labor, ensuring perfect plant spacing and 20% higher tillering.',
          estimatedDuration: isSmall ? '4 Hours' : '1 Day',
          estimatedCostRange: '₹1,500 - ₹2,500 / day',
          farmingTips: [
            'Prepare mat nursery seedlings aged between 15 to 18 days.',
            'Maintain shallow 1-2 cm standing water during transplanting.',
          ],
        );
      } else {
        return AiRecommendation(
          recommendedEquipment: 'Tractor-Mounted Multi-Crop Planter',
          equipmentCategory: 'Seed Drill',
          matchPercentage: 95,
          explanation:
              'Ensures precision drop for $crop seeds with adjustable row spacing, preventing overcrowding and ensuring uniform sunlight exposure.',
          estimatedDuration: isSmall ? '4 Hours' : '1 Day',
          estimatedCostRange: '₹1,000 - ₹1,500 / day',
          farmingTips: [
            'Treat seeds with biological fungicide before loading the hopper.',
            'Drive at a constant, moderate speed to avoid skipped rows.',
          ],
        );
      }
    }

    // 4. SPRAYING (PESTICIDE & FERTILIZER)
    if (crop.contains('Cotton') || crop.contains('Sugarcane') || isLarge) {
      return AiRecommendation(
        recommendedEquipment: 'Tractor-Mounted 400L Boom Sprayer',
        equipmentCategory: 'Pesticide Sprayer',
        matchPercentage: 96,
        explanation:
              'A tractor boom sprayer covers a 12-meter wide swath per pass, spraying 10 acres in under 3 hours. It provides micro-droplet misting that coats both upper and lower leaf surfaces.',
        estimatedDuration: isSmall ? '1 - 2 Hours' : '4 - 6 Hours',
        estimatedCostRange: '₹800 - ₹1,400 / day',
        farmingTips: [
          'Spray during early morning calm winds to prevent pesticide drift.',
          'Always wear protective goggles, face mask, and gloves.',
          'Rinse tank and flush nozzles thoroughly with clean water after each use.',
        ],
      );
    } else {
      return AiRecommendation(
        recommendedEquipment: 'Battery-Assisted High Pressure Power Sprayer',
        equipmentCategory: 'Pesticide Sprayer',
        matchPercentage: 94,
        explanation:
              'For $farmSize growing $crop, a high-pressure motorized sprayer offers easy maneuverability through crop rows with minimal chemical waste.',
        estimatedDuration: '2 - 4 Hours',
        estimatedCostRange: '₹400 - ₹700 / day',
        farmingTips: [
          'Use flat fan nozzles for herbicide and cone nozzles for fungicide.',
          'Check spray wand pressure valve before mixing chemicals.',
        ],
      );
    }
  }
}
