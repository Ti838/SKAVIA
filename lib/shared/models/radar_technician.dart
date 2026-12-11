import 'package:flutter/material.dart';

/// Public specialist profile shown at an approximate service-area location.
class RadarTechnician {
  final String id;
  final String name;
  final String trade;
  final IconData icon;
  final Color color;
  final double rating;
  final int jobs;
  final double distanceKm;
  final double startingRate;
  final double latitude;
  final double longitude;
  final String zone;
  final bool isVerified;
  final bool distanceIsApproximate;

  const RadarTechnician({
    required this.id,
    required this.name,
    required this.trade,
    required this.icon,
    required this.color,
    required this.rating,
    required this.jobs,
    required this.distanceKm,
    required this.startingRate,
    required this.latitude,
    required this.longitude,
    required this.zone,
    this.isVerified = false,
    this.distanceIsApproximate = false,
  });

  /// No seeded specialist records. Public profiles come from Supabase.
  static const List<RadarTechnician> seedTechnicians = [];
}
