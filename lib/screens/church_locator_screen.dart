import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../core/api/api_client.dart';
import '../core/api/api_config.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/church_locator_service.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';

class ChurchLocatorScreen extends StatefulWidget {
  const ChurchLocatorScreen({super.key});

  @override
  State<ChurchLocatorScreen> createState() => _ChurchLocatorScreenState();
}

class _ChurchLocatorScreenState extends State<ChurchLocatorScreen> {
  late final ChurchLocatorService _service;
  final TextEditingController _searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _results;
  Timer? _debounce;

  /// Set while "Near me" is on.
  Position? _position;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _service = ChurchLocatorService(ApiConfig.client);
    _results = _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // FutureBuilder only listens to the latest future, so a slow older search
  // can never replace newer results.
  Future<List<Map<String, dynamic>>> _load() => _service.search(
    _searchController.text,
    latitude: _position?.latitude,
    longitude: _position?.longitude,
  );

  void _search() {
    _debounce?.cancel();
    setState(() => _results = _load());
  }

  /// Filters as the user types, after a short pause.
  void _onChanged(String _) {
    setState(() {}); // update the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _search);
  }

  void _clear() {
    _searchController.clear();
    FocusScope.of(context).unfocus();
    _search();
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _results = future);
    await future.catchError((_) => <Map<String, dynamic>>[]);
  }

  Future<void> _toggleNearMe() async {
    if (_position != null) {
      setState(() => _position = null);
      _search();
      return;
    }

    setState(() => _locating = true);
    try {
      final position = await _service.currentPosition();
      if (!mounted) return;
      setState(() => _position = position);
      _search();
    } on LocationUnavailable catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          action: e.openSettings
              ? const SnackBarAction(
                  label: 'Settings',
                  onPressed: ChurchLocatorService.openLocationSettings,
                )
              : null,
        ),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nearMe = _position != null;

    return YouthScreenScaffold(
      title: 'Church Locator',
      subtitle:
          'Find Church of Uganda congregations and youth fellowship information.',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Search church, parish, diocese or location',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        onPressed: _clear,
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(
              children: [
                FilterChip(
                  selected: nearMe,
                  onSelected: _locating ? null : (_) => _toggleNearMe(),
                  avatar: _locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          nearMe ? Icons.my_location : Icons.location_searching,
                          size: 18,
                          color: AppColors.primary,
                        ),
                  showCheckmark: false,
                  label: Text(_locating ? 'Finding you…' : 'Near me'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    nearMe ? 'Nearest churches first' : '',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              color: AppColors.primary,
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _results,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const YouthLoading(
                      label: 'Loading church locations…',
                    );
                  }

                  if (snapshot.hasError) {
                    return _Fill(
                      child: YouthErrorState(
                        title: 'Church locations could not be loaded',
                        message: snapshot.error is ApiException
                            ? (snapshot.error as ApiException).message
                            : 'Please check your connection and try again.',
                        onRetry: _refresh,
                      ),
                    );
                  }

                  final items = snapshot.data ?? const <Map<String, dynamic>>[];
                  if (items.isEmpty) {
                    return _Fill(
                      child: YouthEmptyState(
                        icon: Icons.church_outlined,
                        title: 'No church locations found',
                        message: nearMe
                            ? 'No churches with a map location were found near you. Try searching by name instead.'
                            : 'Try another church name, parish, diocese or location.',
                      ),
                    );
                  }

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _ChurchCard(church: items[index]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Fill extends StatelessWidget {
  const _Fill({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      SizedBox(height: MediaQuery.sizeOf(context).height * .5, child: child),
    ],
  );
}

class _ChurchCard extends StatelessWidget {
  const _ChurchCard({required this.church});
  final Map<String, dynamic> church;

  @override
  Widget build(BuildContext context) {
    final name = ChurchLocatorService.name(church);
    final place = ChurchLocatorService.placeLine(church);
    final address = ChurchLocatorService.address(church);
    final phone = ChurchLocatorService.phone(church);
    final distance = ChurchLocatorService.distanceKm(church);
    final lat = ChurchLocatorService.latitude(church);
    final lng = ChurchLocatorService.longitude(church);
    final serviceTimes = '${church['service_times'] ?? ''}'.trim();
    final youthTimes = '${church['youth_fellowship_times'] ?? ''}'.trim();

    final directionsUrl = lat != null && lng != null
        ? 'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'
        : address.isNotEmpty
        ? 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeQueryComponent('$name, $address')}'
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(Icons.church_outlined, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      if (place.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          place,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (distance != null)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFaint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      ChurchLocatorService.formatDistance(distance),
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            if (address.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InfoRow(icon: Icons.location_on_outlined, text: address),
            ],
            if (serviceTimes.isNotEmpty) ...[
              const SizedBox(height: 8),
              _InfoRow(
                icon: Icons.schedule_rounded,
                text: 'Services: $serviceTimes',
              ),
            ],
            if (youthTimes.isNotEmpty) ...[
              const SizedBox(height: 8),
              _InfoRow(
                icon: Icons.groups_outlined,
                text: 'Youth fellowship: $youthTimes',
              ),
            ],
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 8),
              _InfoRow(icon: Icons.phone_outlined, text: phone),
            ],
            if (directionsUrl != null || phone.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  if (directionsUrl != null)
                    TextButton.icon(
                      onPressed: () => openExternalUrl(context, directionsUrl),
                      icon: const Icon(Icons.directions_outlined, size: 18),
                      label: const Text('Directions'),
                    ),
                  if (phone.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => openExternalUrl(
                        context,
                        'tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}',
                      ),
                      icon: const Icon(Icons.call_outlined, size: 18),
                      label: const Text('Call'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
        ),
      ],
    );
  }
}
