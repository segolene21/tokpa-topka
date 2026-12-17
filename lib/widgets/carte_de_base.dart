import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/arret.dart';
import '../models/bus.dart';
import '../models/ligne.dart';

/// Fond de carte OpenStreetMap, commun à tous les écrans.
TileLayer coucheOpenStreetMap() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.tokpatokpa.tokpa_tokpa',
    );

/// Mention obligatoire des contributeurs OpenStreetMap.
Widget attributionOpenStreetMap() => const Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: EdgeInsets.all(4),
        child: ColoredBox(
          color: Color(0xCCFFFFFF),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text('© contributeurs OpenStreetMap', style: TextStyle(fontSize: 10)),
          ),
        ),
      ),
    );

/// Marqueur d'un arrêt de bus.
Marker marqueurArret(Arret arret, {VoidCallback? onTap}) => Marker(
      point: arret.position,
      width: 30,
      height: 30,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black87, width: 2),
          ),
          child: const Icon(Icons.directions_bus, size: 16, color: Colors.black87),
        ),
      ),
    );

/// Marqueur d'un bus en service, à la couleur de sa ligne.
Marker marqueurBus(Bus bus, Ligne ligne) => Marker(
      point: bus.position,
      width: 40,
      height: 40,
      child: Container(
        decoration: BoxDecoration(
          color: ligne.couleur,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
        ),
        alignment: Alignment.center,
        child: Text(
          ligne.numero,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );

/// Marqueur de la position du client.
Marker marqueurClient(LatLng position) => Marker(
      point: position,
      width: 22,
      height: 22,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.blue,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black38)],
        ),
      ),
    );
