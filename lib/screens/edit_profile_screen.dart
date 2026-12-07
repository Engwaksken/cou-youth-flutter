import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/branding_service.dart';
import '../services/profile_service.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/date_of_birth_dropdowns.dart';

/// Every field of the youth profile, matching the website's profile page.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, this.service});

  /// For tests.
  final ProfileService? service;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final ProfileService _service = widget.service ?? ProfileService();
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _school = TextEditingController();
  // A church the member types when theirs is not in the list.
  final _otherChurch = TextEditingController();
  final _picker = ImagePicker();

  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  bool _hasYouthProfile = false;
  bool _phoneVerified = false;
  DateTime? _birthday;
  bool _profilePublic = false;

  List<Diocese> _dioceses = const [];
  int? _dioceseId;
  List<LocalChurch> _churches = const [];
  bool _churchesLoading = false;
  int? _churchId;
  String? _churchName;
  bool _typingChurch = false;

  List<String> _interests = [];
  List<String> _talents = [];
  List<String> _skills = [];
  List<String> _ministry = [];

  String? _photoUrl;
  XFile? _pickedPhoto;
  Uint8List? _pickedBytes;
  bool _removePhoto = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _school.dispose();
    _otherChurch.dispose();
    super.dispose();
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static List<String> _tags(Object? value) => value is List
      ? value
            .map((item) => '$item'.trim())
            .where((item) => item.isNotEmpty)
            .toList()
      : <String>[];

  static int? _int(Object? value) =>
      value == null ? null : int.tryParse('$value');

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        _service.me(),
        _service.dioceses().catchError((_) => const <Diocese>[]),
      ]);
      final response = results[0] as Map<String, dynamic>;
      final user = _map(response['user']);
      final profile = _map(response['youth_profile']);
      final verification = _map(response['verification']);

      _name.text = '${user['name'] ?? ''}';
      _email.text = '${user['email'] ?? ''}';
      _phone.text = '${user['phone'] ?? ''}';
      _school.text = '${profile['school_institution'] ?? ''}';

      final dioceseId = _int(profile['diocese_id']);
      final churchId = _int(profile['organisation_unit_id']);
      final typedChurch = '${profile['other_church_name'] ?? ''}'.trim();
      final photo =
          '${profile['profile_photo'] ?? user['profile_photo'] ?? ''}';

      if (!mounted) return;
      setState(() {
        _hasYouthProfile = response['youth_profile'] is Map;
        _phoneVerified = verification['phone_verified'] == true;
        _birthday = DateTime.tryParse('${profile['date_of_birth'] ?? ''}');
        _profilePublic =
            profile['profile_public'] == true || profile['profile_public'] == 1;
        _dioceses = results[1] as List<Diocese>;
        _dioceseId = dioceseId;
        _churchId = churchId;
        _typingChurch = churchId == null && typedChurch.isNotEmpty;
        _otherChurch.text = typedChurch;
        _churchName = _typingChurch || profile['church_name'] == null
            ? null
            : '${profile['church_name']}';
        _interests = _tags(profile['interests']);
        _talents = _tags(profile['talents']);
        _skills = _tags(profile['skills']);
        _ministry = _tags(profile['ministry_interests']);
        _photoUrl = photo.isEmpty ? null : BrandingService.resolveUrl(photo);
        _loading = false;
      });
      if (dioceseId != null) _loadChurches(dioceseId);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError = 'Your profile could not be loaded.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadChurches(int dioceseId) async {
    setState(() => _churchesLoading = true);
    try {
      final churches = await _service.churches(dioceseId);
      if (!mounted || _dioceseId != dioceseId) return;
      setState(() {
        _churches = churches;
        final current = churches.where((church) => church.id == _churchId);
        if (current.isNotEmpty) _churchName = current.first.label;
      });
    } catch (_) {
      if (mounted && _dioceseId == dioceseId) {
        setState(() => _churches = const []);
      }
    } finally {
      if (mounted) setState(() => _churchesLoading = false);
    }
  }

  Future<void> _pickPhoto() async {
    final photo = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 82,
    );
    if (photo == null) return;
    final bytes = await photo.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pickedPhoto = photo;
      _pickedBytes = bytes;
      _removePhoto = false;
    });
  }

  Future<void> _pickDiocese() async {
    final picked = await _choose<Diocese>(
      title: 'Your diocese',
      items: _dioceses,
      label: (diocese) => diocese.name,
      selected: (diocese) => diocese.id == _dioceseId,
    );
    if (picked == null || picked.id == _dioceseId) return;
    setState(() {
      _dioceseId = picked.id;
      _churchId = null;
      _churchName = null;
      _typingChurch = false;
      _otherChurch.clear();
      _churches = const [];
      _fieldErrors = {..._fieldErrors}..remove('diocese_id');
    });
    _loadChurches(picked.id);
  }

  Future<void> _pickChurch() async {
    const notListed = LocalChurch(id: 0, name: 'Other (type my church)');
    final picked = await _choose<LocalChurch>(
      title: 'Your local church',
      items: [..._churches, notListed],
      label: (church) => church.label,
      selected: (church) => church.id == 0
          ? _typingChurch
          : church.id == _churchId && !_typingChurch,
      searchable: _churches.length > 8,
    );
    if (picked == null) return;
    setState(() {
      _typingChurch = picked.id == 0;
      _churchId = picked.id == 0 ? null : picked.id;
      _churchName = picked.id == 0 ? null : picked.label;
      if (!_typingChurch) _otherChurch.clear();
      _fieldErrors = {..._fieldErrors}
        ..remove('organisation_unit_id')
        ..remove('other_church_name');
    });
  }

  /// Whether the member types their church: they chose "Other", or the diocese has no churches listed.
  bool get _showChurchName =>
      _typingChurch ||
      (_dioceseId != null && !_churchesLoading && _churches.isEmpty);

  Future<T?> _choose<T>({
    required String title,
    required List<T> items,
    required String Function(T) label,
    required bool Function(T) selected,
    bool searchable = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PickerSheet<T>(
        title: title,
        items: items,
        label: label,
        selected: selected,
        searchable: searchable,
      ),
    );
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _error = null;
      _fieldErrors = const {};
    });
    if (!_formKey.currentState!.validate()) return;
    if (_hasYouthProfile && _birthday == null) {
      setState(
        () => _fieldErrors = {'date_of_birth': 'Choose your date of birth.'},
      );
      return;
    }
    final typedChurch = _otherChurch.text.trim();
    if (_hasYouthProfile && _typingChurch && typedChurch.isEmpty) {
      setState(
        () => _fieldErrors = {
          'other_church_name': 'Type the name of your church.',
        },
      );
      return;
    }
    setState(() => _saving = true);

    try {
      final school = _school.text.trim();
      final body = <String, dynamic>{
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        if (!_phoneVerified)
          'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        // Staff accounts have no youth profile; only their account details are sent.
        if (_hasYouthProfile) ...{
          'school_institution': school.isEmpty ? null : school,
          'profile_public': _profilePublic,
          'diocese_id': _dioceseId,
          'organisation_unit_id': _showChurchName ? null : _churchId,
          'other_church_name':
              _showChurchName && typedChurch.isNotEmpty ? typedChurch : null,
          'interests': _interests,
          'talents': _talents,
          'skills': _skills,
          'ministry_interests': _ministry,
          if (_birthday != null) 'date_of_birth': _date(_birthday!),
        },
        if (_removePhoto) 'remove_photo': true,
      };
      if (_pickedPhoto != null && _pickedBytes != null) {
        body['profile_photo_base64'] = base64Encode(_pickedBytes!);
        body['profile_photo_name'] = _pickedPhoto!.name;
      }

      await _service.update(body);
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated.')));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final errors = e.data?['errors'];
      setState(() {
        _fieldErrors = errors is Map
            ? {
                for (final entry in errors.entries)
                  '${entry.key}':
                      entry.value is List && (entry.value as List).isNotEmpty
                      ? '${(entry.value as List).first}'
                      : '${entry.value}',
              }
            : const {};
        _error = _fieldErrors.isEmpty
            ? e.message
            : 'Please check the highlighted fields.';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'We could not update your profile. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return YouthScreenScaffold(
      title: 'Edit profile',
      subtitle: 'Keep your youth profile details up to date.',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: _loading
          ? Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _loadError != null
          ? _LoadError(message: _loadError!, onRetry: _load)
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                children: [
                  _photoCard(),
                  const SizedBox(height: 12),
                  _Section(
                    title: 'About you',
                    children: [
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: const Icon(Icons.person_outline),
                          errorText: _fieldErrors['name'],
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'Enter your full name.'
                            : null,
                      ),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: const Icon(Icons.email_outlined),
                          errorText: _fieldErrors['email'],
                        ),
                        validator: (value) {
                          final text = (value ?? '').trim();
                          if (text.isEmpty) return 'Enter your email address.';
                          if (!text.contains('@')) {
                            return 'Enter a valid email address.';
                          }
                          return null;
                        },
                      ),
                      TextFormField(
                        controller: _phone,
                        readOnly: _phoneVerified,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'Phone number',
                          hintText: 'e.g. 0772 123456',
                          prefixIcon: const Icon(Icons.phone_outlined),
                          suffixIcon: _phoneVerified
                              ? const Icon(
                                  Icons.verified_rounded,
                                  color: AppColors.success,
                                )
                              : null,
                          helperText: _phoneVerified
                              ? 'Verified. A verified number can only be changed through phone verification.'
                              : 'You will be asked to verify it by SMS.',
                          helperMaxLines: 2,
                          errorText: _fieldErrors['phone'],
                        ),
                      ),
                      if (_hasYouthProfile)
                        DateOfBirthDropdowns(
                          initialValue: _birthday,
                          enabled: !_saving,
                          helperText: 'The platform is for ages 13 to 35.',
                          errorText: _fieldErrors['date_of_birth'],
                          onChanged: (value) => setState(() {
                            _birthday = value;
                            _fieldErrors = {..._fieldErrors}
                              ..remove('date_of_birth');
                          }),
                        ),
                    ],
                  ),
                  if (_hasYouthProfile) ...[
                    const SizedBox(height: 12),
                    _Section(
                      title: 'Your church',
                      children: [
                        _PickerField(
                          icon: Icons.account_balance_outlined,
                          label: 'Diocese',
                          value: _dioceses
                              .where((d) => d.id == _dioceseId)
                              .map((d) => d.name)
                              .firstOrNull,
                          placeholder: _dioceses.isEmpty
                              ? 'Dioceses could not be loaded'
                              : 'Choose your diocese',
                          error: _fieldErrors['diocese_id'],
                          onTap: _saving || _dioceses.isEmpty
                              ? null
                              : _pickDiocese,
                        ),
                        _PickerField(
                          icon: Icons.church_outlined,
                          label: 'Local church',
                          value: _typingChurch
                              ? 'Other (not in the list)'
                              : _churchName,
                          placeholder: _dioceseId == null
                              ? 'Choose your diocese first'
                              : _churchesLoading
                              ? 'Loading churches…'
                              : _churches.isEmpty
                              ? 'No churches listed for this diocese yet'
                              : 'Choose your local church',
                          helper:
                              _dioceseId != null &&
                                  !_churchesLoading &&
                                  _churches.isEmpty
                              ? 'No churches are listed here yet. Type yours below.'
                              : _typingChurch
                              ? null
                              : 'Not in the list? Choose "Other" and type it in.',
                          error: _fieldErrors['organisation_unit_id'],
                          onTap:
                              _saving ||
                                  _dioceseId == null ||
                                  _churchesLoading ||
                                  _churches.isEmpty
                              ? null
                              : _pickChurch,
                        ),
                        if (_showChurchName)
                          TextFormField(
                            controller: _otherChurch,
                            enabled: !_saving,
                            maxLength: 190,
                            textCapitalization: TextCapitalization.words,
                            onChanged: (_) {
                              if (_fieldErrors.containsKey('other_church_name')) {
                                setState(
                                  () => _fieldErrors = {..._fieldErrors}
                                    ..remove('other_church_name'),
                                );
                              }
                            },
                            decoration: InputDecoration(
                              labelText: "Your church's name",
                              hintText: "e.g. St Paul's Church, Ntinda",
                              prefixIcon: const Icon(Icons.edit_location_alt_outlined),
                              counterText: '',
                              errorText: _fieldErrors['other_church_name'],
                            ),
                          ),
                        TextFormField(
                          controller: _school,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: 'School, college or work',
                            prefixIcon: const Icon(Icons.school_outlined),
                            errorText: _fieldErrors['school_institution'],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _Section(
                      title: 'Interests and gifts',
                      subtitle:
                          'Helps leaders invite you to the right groups, events and ministries.',
                      children: [
                        TagField(
                          label: 'Interests',
                          hint: 'e.g. Music, Football, Reading',
                          tags: _interests,
                          error: _fieldErrors['interests'],
                          onChanged: (tags) =>
                              setState(() => _interests = tags),
                        ),
                        TagField(
                          label: 'Talents',
                          hint: 'e.g. Singing, Drums, Drawing',
                          tags: _talents,
                          error: _fieldErrors['talents'],
                          onChanged: (tags) => setState(() => _talents = tags),
                        ),
                        TagField(
                          label: 'Skills',
                          hint: 'e.g. Photography, Sound, First aid',
                          tags: _skills,
                          error: _fieldErrors['skills'],
                          onChanged: (tags) => setState(() => _skills = tags),
                        ),
                        TagField(
                          label: 'Ministry interests',
                          hint: 'e.g. Worship, Missions, Media',
                          tags: _ministry,
                          error: _fieldErrors['ministry_interests'],
                          onChanged: (tags) => setState(() => _ministry = tags),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _Section(
                      title: 'Privacy',
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _profilePublic,
                          title: const Text('Show me in the youth directory'),
                          subtitle: const Text(
                            'Other members can see your name, photo, church and interests.',
                          ),
                          onChanged: _saving
                              ? null
                              : (value) =>
                                    setState(() => _profilePublic = value),
                        ),
                      ],
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    _Banner(message: _error!),
                  ],
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving...' : 'Save changes'),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _photoCard() {
    ImageProvider<Object>? image;
    if (_pickedBytes != null) {
      image = MemoryImage(_pickedBytes!);
    } else if (_photoUrl != null && !_removePhoto) {
      image = NetworkImage(_photoUrl!);
    }
    final hasPhoto = image != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 46,
                  backgroundColor: AppColors.primaryLight,
                  backgroundImage: image,
                  child: hasPhoto
                      ? null
                      : Icon(
                          Icons.person_outline,
                          size: 42,
                          color: AppColors.primary,
                        ),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: IconButton.filled(
                    tooltip: 'Change profile photo',
                    onPressed: _saving ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                  ),
                ),
              ],
            ),
            if (hasPhoto)
              TextButton.icon(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        _pickedPhoto = null;
                        _pickedBytes = null;
                        _removePhoto = _photoUrl != null;
                      }),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove photo'),
              ),
            if (_fieldErrors['profile_photo_base64'] != null)
              Text(
                _fieldErrors['profile_photo_base64']!,
                style: const TextStyle(color: AppColors.error),
              ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
            for (final child in children) ...[
              const SizedBox(height: 14),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// Looks like a text field; opens a picker when tapped.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.icon,
    required this.label,
    required this.placeholder,
    this.value,
    this.helper,
    this.error,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final String placeholder;
  final String? helper;
  final String? error;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label: ${value ?? placeholder}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            hintText: placeholder,
            prefixIcon: Icon(icon),
            suffixIcon: const Icon(Icons.expand_more_rounded),
            helperText: helper,
            helperMaxLines: 2,
            errorText: error,
            errorMaxLines: 3,
            enabled: onTap != null || value != null,
          ),
          child: value == null ? null : Text(value!),
        ),
      ),
    );
  }
}

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({
    required this.title,
    required this.items,
    required this.label,
    required this.selected,
    required this.searchable,
  });

  final String title;
  final List<T> items;
  final String Function(T) label;
  final bool Function(T) selected;
  final bool searchable;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<_PickerSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final items = query.isEmpty
        ? widget.items
        : widget.items
              .where((item) => widget.label(item).toLowerCase().contains(query))
              .toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                widget.title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  autofocus: false,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search',
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            Expanded(
              child: items.isEmpty
                  ? const Center(child: Text('Nothing matches your search.'))
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final selected = widget.selected(item);
                        return ListTile(
                          title: Text(widget.label(item)),
                          selected: selected,
                          trailing: selected
                              ? const Icon(Icons.check_rounded)
                              : null,
                          onTap: () => Navigator.of(context).pop(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Short entries shown as chips: type one and press add or Enter. Commas split entries.
class TagField extends StatefulWidget {
  const TagField({
    super.key,
    required this.label,
    required this.tags,
    required this.onChanged,
    this.hint,
    this.error,
  });

  final String label;
  final String? hint;
  final String? error;
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;

  @override
  State<TagField> createState() => _TagFieldState();
}

class _TagFieldState extends State<TagField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final entries = _controller.text
        .split(',')
        .map((entry) => entry.trim())
        .where((entry) => entry.isNotEmpty && entry.length <= 80);
    final tags = [...widget.tags];
    for (final entry in entries) {
      if (tags.length >= 30) break;
      if (!tags.any((tag) => tag.toLowerCase() == entry.toLowerCase())) {
        tags.add(entry);
      }
    }
    _controller.clear();
    widget.onChanged(tags);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          maxLength: 80,
          onSubmitted: (_) => _add(),
          onChanged: (value) {
            if (value.endsWith(',')) _add();
          },
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
            counterText: '',
            errorText: widget.error,
            suffixIcon: IconButton(
              tooltip: 'Add to ${widget.label.toLowerCase()}',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: _add,
            ),
          ),
        ),
        if (widget.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final tag in widget.tags)
                InputChip(
                  label: Text(tag),
                  onDeleted: () =>
                      widget.onChanged([...widget.tags]..remove(tag)),
                  deleteButtonTooltipMessage: 'Remove $tag',
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.error)),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
