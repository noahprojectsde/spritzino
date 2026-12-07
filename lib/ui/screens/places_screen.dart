import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

class PlacesScreen extends StatelessWidget {
  const PlacesScreen({super.key, required this.year});
  final int year;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final places = s.stats.places(year);
    final maxCount = places.isEmpty ? 1 : places.first.count;

    return Scaffold(
      appBar: AppBar(title: Text('Spritz-Orte $year')),
      body: places.isEmpty
          ? ListView(children: [
              EmptyHint(
                emoji: '🗺️',
                text: s.settings.locationEnabled
                    ? 'Noch keine Orte gespeichert. Ab jetzt merkt sich die App, wo du deinen Spritz trinkst.'
                    : 'Aktiviere die Ortsfunktion, um eine Karte deiner Lieblings-Spritz-Orte zu bekommen. Orte bleiben nur auf deinem Handy.',
              ),
              if (!s.settings.locationEnabled)
                Center(
                  child: FilledButton(
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const SettingsScreen())),
                    child: const Text('Zu den Einstellungen'),
                  ),
                ),
            ])
          : Column(children: [
              SizedBox(
                height: 300,
                child: FlutterMap(
                  options: MapOptions(
                    initialCameraFit: places.length == 1
                        ? null
                        : CameraFit.coordinates(
                            coordinates: [
                              for (final p in places) LatLng(p.lat, p.lon)
                            ],
                            padding: const EdgeInsets.all(40),
                            maxZoom: 15,
                          ),
                    initialCenter: LatLng(places.first.lat, places.first.lon),
                    initialZoom: 14,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'de.noahprojects.spritzino',
                    ),
                    MarkerLayer(markers: [
                      for (final p in places)
                        Marker(
                          point: LatLng(p.lat, p.lon),
                          width: 34 + 16 * p.count / maxCount,
                          height: 34 + 16 * p.count / maxCount,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: SpritzColors.spritzGradient,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            alignment: Alignment.center,
                            child: Text('${p.count}',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ),
                    ]),
                    SimpleAttributionWidget(
                      source: const Text('OpenStreetMap contributors'),
                      onTap: () => launchUrl(
                          Uri.parse('https://openstreetmap.org/copyright')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: places.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) {
                    final p = places[i];
                    return Card(
                      child: ListTile(
                        leading: Text(i == 0 ? '👑' : '📍',
                            style: const TextStyle(fontSize: 24)),
                        title: Text(p.name),
                        subtitle: i == 0 ? const Text('Dein Lieblingsort') : null,
                        trailing: Text('${p.count}×',
                            style: playfair(20, color: SpritzColors.orange)),
                      ),
                    );
                  },
                ),
              ),
            ]),
    );
  }
}
