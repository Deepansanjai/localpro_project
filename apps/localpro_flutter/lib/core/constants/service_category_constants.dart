import 'package:flutter/material.dart';

/// Controlled canonical model representing a verified service category.
class ServiceCategory {
  final String id;
  final String name;
  final IconData icon;
  final String description;

  const ServiceCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
  });
}

/// Master controlled taxonomy of all approved service categories in LocalPro.
class ServiceCategoryConstants {
  static const String plumber = 'plumber';
  static const String electrician = 'electrician';
  static const String cleaner = 'cleaner';
  static const String carpenter = 'carpenter';
  static const String painter = 'painter';
  static const String acTechnician = 'ac_technician';
  static const String washingMachine = 'washing_machine';
  static const String refrigerator = 'refrigerator';
  static const String waterPurifier = 'water_purifier';
  static const String pestControl = 'pest_control';
  static const String gardener = 'gardener';
  static const String applianceTechnician = 'appliance_technician';
  static const String mechanic = 'mechanic';
  static const String other = 'other';

  static const List<ServiceCategory> allCategories = [
    ServiceCategory(
      id: plumber,
      name: 'Plumber',
      icon: Icons.plumbing,
      description: 'Pipe leaks, taps, drainage, bathroom fittings, water tank repairs',
    ),
    ServiceCategory(
      id: electrician,
      name: 'Electrician',
      icon: Icons.electric_bolt,
      description: 'Wiring, MCB switches, socket repairs, lights, fans, power faults',
    ),
    ServiceCategory(
      id: cleaner,
      name: 'Cleaner',
      icon: Icons.cleaning_services,
      description: 'Deep home cleaning, kitchen scrubbing, bathroom sanitation, sofa cleaning',
    ),
    ServiceCategory(
      id: carpenter,
      name: 'Carpenter',
      icon: Icons.carpenter,
      description: 'Furniture assembly, doors, locks, wooden repairs, modular fittings',
    ),
    ServiceCategory(
      id: painter,
      name: 'Painter',
      icon: Icons.format_paint,
      description: 'Interior & exterior wall painting, waterproof coating, touch-ups',
    ),
    ServiceCategory(
      id: acTechnician,
      name: 'AC Technician',
      icon: Icons.ac_unit,
      description: 'AC servicing, gas refilling, cooling diagnostics, split & window AC repairs',
    ),
    ServiceCategory(
      id: washingMachine,
      name: 'Washing Machine Technician',
      icon: Icons.local_laundry_service,
      description: 'Front load, top load, spin cycle, motor and drainage repairs',
    ),
    ServiceCategory(
      id: refrigerator,
      name: 'Refrigerator Technician',
      icon: Icons.kitchen,
      description: 'Fridge cooling issues, compressor faults, gas charging, defrosting',
    ),
    ServiceCategory(
      id: waterPurifier,
      name: 'RO / Water Purifier',
      icon: Icons.water_drop,
      description: 'Filter replacement, membrane servicing, TDS adjustments, leak fixes',
    ),
    ServiceCategory(
      id: pestControl,
      name: 'Pest Control',
      icon: Icons.pest_control,
      description: 'Cockroach, termite, bed bug, and rodent treatment services',
    ),
    ServiceCategory(
      id: gardener,
      name: 'Gardener',
      icon: Icons.yard,
      description: 'Lawn mowing, plant pruning, landscaping, garden maintenance',
    ),
    ServiceCategory(
      id: applianceTechnician,
      name: 'Appliance Technician',
      icon: Icons.home_repair_service,
      description: 'Microwaves, chimneys, geysers, induction cooktops, small appliances',
    ),
    ServiceCategory(
      id: mechanic,
      name: 'Mechanic',
      icon: Icons.car_repair,
      description: 'Two-wheeler and vehicle roadside diagnostics, tyre & battery repairs',
    ),
    ServiceCategory(
      id: other,
      name: 'Other Specialist',
      icon: Icons.construction,
      description: 'General handyman and custom specialized trade services',
    ),
  ];

  /// Get category model by exact ID (e.g. 'plumber')
  static ServiceCategory getById(String id) {
    final normalized = normalizeId(id);
    return allCategories.firstWhere(
      (c) => c.id == normalized,
      orElse: () => allCategories.firstWhere((c) => c.id == other),
    );
  }

  /// Get display name by ID
  static String getName(String id) {
    return getById(id).name;
  }

  /// Get icon by ID
  static IconData getIcon(String id) {
    return getById(id).icon;
  }

  /// Normalizes any legacy or free-text query to a controlled category ID
  static String normalizeId(String query) {
    final q = query.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    if (q.contains('plumb')) return plumber;
    if (q.contains('electr')) return electrician;
    if (q.contains('clean')) return cleaner;
    if (q.contains('carpent')) return carpenter;
    if (q.contains('paint')) return painter;
    if (q.contains('ac_') || q.contains('air_cond') || q.contains('cooling') || q == 'ac') return acTechnician;
    if (q.contains('wash') || q.contains('laundry')) return washingMachine;
    if (q.contains('fridge') || q.contains('refrig')) return refrigerator;
    if (q.contains('water') || q.contains('purif') || q.contains('ro_') || q == 'ro') return waterPurifier;
    if (q.contains('pest')) return pestControl;
    if (q.contains('garden') || q.contains('lawn')) return gardener;
    if (q.contains('appliance') || q.contains('geyser') || q.contains('chimney') || q.contains('oven')) return applianceTechnician;
    if (q.contains('mechanic') || q.contains('vehicle') || q.contains('bike') || q.contains('car')) return mechanic;
    
    // Exact match lookup
    for (final cat in allCategories) {
      if (cat.id == q || cat.name.toLowerCase() == query.trim().toLowerCase()) {
        return cat.id;
      }
    }
    return other;
  }

  /// Converts a free-text name or ID to list of valid canonical category IDs
  static List<String> sanitizeCategoryIds(List<dynamic>? rawIds, {String? primaryCategory}) {
    final Set<String> sanitized = {};
    if (primaryCategory != null && primaryCategory.isNotEmpty) {
      sanitized.add(normalizeId(primaryCategory));
    }
    if (rawIds != null) {
      for (final id in rawIds) {
        if (id != null && id.toString().trim().isNotEmpty) {
          final norm = normalizeId(id.toString());
          if (norm != 'n_a' && norm != 'na') {
            sanitized.add(norm);
          }
        }
      }
    }
    if (sanitized.isEmpty) {
      sanitized.add(plumber);
    }
    return sanitized.toList();
  }
}
