import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/constants/app_text_styles.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/app_dropdown.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/utils/description_text.dart';
import '../../core/utils/signature_order.dart';
import '../../data/models/deal_model.dart';
import '../../providers/owner_restaurant_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';
import '../../core/services/restaurant_draft_store.dart';
import 'dish_form_sheet.dart';
import 'restaurant_location_picker_screen.dart';
import 'owner_workspace_screen.dart';
import 'restaurant_details_fields.dart';

class CreateEditRestaurantScreen extends StatefulWidget {
  final DealModel? restaurant;
  final bool isResubmission;
  final bool isInitialSetup;

  const CreateEditRestaurantScreen({
    super.key,
    this.restaurant,
    this.isResubmission = false,
    this.isInitialSetup = false,
  });

  @override
  State<CreateEditRestaurantScreen> createState() =>
      _CreateEditRestaurantScreenState();
}

class _CreateEditRestaurantScreenState extends State<CreateEditRestaurantScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  late Map<String, dynamic> _extra;
  int _leadImageIndex = 0;

  late final TextEditingController _titleController;
  late final TextEditingController _shortDescController;
  late final TextEditingController _descController;
  late final TextEditingController _priceController;
  late final TextEditingController _addressController;
  late final TextEditingController _cityController;
  late final TextEditingController _countryController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  final ImagePicker _imagePicker = ImagePicker();
  late final List<String> _existingImages;
  final List<XFile> _newImages = [];
  final Map<String, String> _photoCategories = {};
  final List<Map<String, dynamic>> _signatureDishes = [];
  Timer? _draftTimer;
  String? _draftUserId;
  bool _draftReady = false;
  bool _submitted = false;
  static const _photoLabels = {
    'interior': 'Innenbereich',
    'exterior': 'Außenbereich',
    'other': 'Weitere Restaurantbereiche',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final r = widget.restaurant;
    _extra = restaurantExtraFields(r);
    _leadImageIndex = r == null
        ? 0
        : r.images.indexOf(r.firstImage).clamp(0, 1000);
    _titleController = TextEditingController(text: r?.title ?? '');
    _shortDescController = TextEditingController(
      text: r?.shortDescription ?? '',
    );
    _descController = TextEditingController(
      text: plainDescription(r?.description ?? ''),
    );
    _priceController = TextEditingController(
      text: r?.price != null ? r!.price.toStringAsFixed(2) : '0.00',
    );
    _existingImages = List<String>.from(r?.images ?? const <String>[]);
    _addressController = TextEditingController(text: r?.location.address ?? '');
    _cityController = TextEditingController(text: r?.location.city ?? '');
    _countryController = TextEditingController(
      text: r?.location.country ?? 'Deutschland',
    );
    _latController = TextEditingController(
      text: r?.location.latitude != null ? r!.location.latitude.toString() : '',
    );
    _lngController = TextEditingController(
      text: r?.location.longitude != null
          ? r!.location.longitude.toString()
          : '',
    );
    for (var i = 0; i < _existingImages.length; i++) {
      _photoCategories[_existingImages[i]] =
          i < (r?.photoCategories.length ?? 0)
          ? r!.photoCategories[i]
          : 'other';
    }
    if (r == null) {
      _draftUserId = context.read<AuthProvider>().currentUser?.id;
      _restoreDraft();
    } else {
      _draftReady = true;
    }
  }

  Map<String, TextEditingController> get _draftFields => {
    'title': _titleController,
    'shortDescription': _shortDescController,
    'description': _descController,
    'address': _addressController,
    'city': _cityController,
    'country': _countryController,
    'latitude': _latController,
    'longitude': _lngController,
  };

  Future<void> _restoreDraft() async {
    final id = _draftUserId;
    final draft = id == null ? null : await RestaurantDraftStore.load(id);
    if (!mounted) return;
    if (draft != null) {
      if (draft['extra'] is Map) {
        _extra = {..._extra, ...Map<String, dynamic>.from(draft['extra'])};
      }
      _leadImageIndex = (draft['leadImageIndex'] as num?)?.toInt() ?? 0;
      for (final entry in _draftFields.entries) {
        entry.value.text = draft[entry.key] as String? ?? entry.value.text;
      }
      _newImages.addAll((draft['imageFiles'] as List).cast<XFile>());
      final categories = (draft['newPhotoCategories'] as List).cast<String>();
      for (var i = 0; i < _newImages.length; i++) {
        _photoCategories[_newImages[i].path] = categories[i];
      }
      _signatureDishes.addAll(
        (draft['signatureDishes'] as List).map(
          (dish) => Map<String, dynamic>.from(dish as Map),
        ),
      );
    }
    setState(() => _draftReady = true);
  }

  void _scheduleDraft() {
    if (!_draftReady || _draftUserId == null || _submitted) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 350), _saveDraft);
  }

  Future<void> _saveDraft() async {
    final id = _draftUserId;
    if (id == null || !_draftReady || _submitted) return;
    try {
      await RestaurantDraftStore.save(id, {
        'extra': _extra,
        'leadImageIndex': _leadImageIndex,
        for (final entry in _draftFields.entries) entry.key: entry.value.text,
        'imageFiles': List<XFile>.from(_newImages),
        'newPhotoCategories': [
          for (final image in _newImages)
            _photoCategories[image.path] ?? 'other',
        ],
        'signatureDishes': [
          for (final dish in _signatureDishes)
            {
              ...dish,
              'imageFiles': List<XFile>.from(dish['imageFiles'] as List),
            },
        ],
      });
    } catch (_) {
      if (mounted) {
        _showImageMessage(
          'Entwurf konnte nicht gespeichert werden. Bitte erneut versuchen.',
        );
      }
    }
  }

  Future<void> _leaveForm() async {
    await _saveDraft();
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const OwnerWorkspaceScreen()),
      );
    }
  }

  Future<void> _editSignatureDish([int? index]) async {
    final draft = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DishFormSheet(
        draftOnly: true,
        draft: index == null ? null : _signatureDishes[index],
        otherDrafts: [
          for (var i = 0; i < _signatureDishes.length; i++)
            if (i != index) _signatureDishes[i],
        ],
      ),
    );
    if (draft == null || !mounted) return;
    setState(() {
      if (index == null) {
        _signatureDishes.add(draft);
      } else {
        _signatureDishes[index] = draft;
      }
    });
    _scheduleDraft();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveDraft();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftTimer?.cancel();
    _saveDraft();
    _titleController.dispose();
    _shortDescController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _countryController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  int get _imageCount => _existingImages.length + _newImages.length;

  Future<void> _pickRestaurantImages(String category) async {
    final remaining =
        (4 - _photoCategories.values.where((value) => value == category).length)
            .clamp(
              0,
              (10 - _existingImages.length - _newImages.length).clamp(0, 10),
            );
    if (remaining <= 0) {
      _showImageMessage(
        'Maximal 10 Restaurantfotos insgesamt und 4 pro Bereich.',
      );
      return;
    }

    final selected = await _imagePicker.pickMultiImage(
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (!mounted || selected.isEmpty) return;

    final leadKey = _currentLeadKey;
    setState(() {
      for (final image in selected.take(remaining)) {
        _newImages.add(image);
        _photoCategories[image.path] = category;
      }
      _restoreLeadKey(leadKey);
    });
    _scheduleDraft();
    if (selected.length > remaining) {
      _showImageMessage(
        'Es wurden nur $remaining weitere Bilder hinzugef\u00fcgt.',
      );
    }
  }

  Future<void> _replaceImage(int index) async {
    final selected = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (!mounted || selected == null) return;

    final leadKey = _currentLeadKey;
    setState(() {
      final oldKey = index < _newImages.length
          ? _newImages[index].path
          : _existingImages[index - _newImages.length];
      final category = _photoCategories.remove(oldKey) ?? 'other';
      if (index < _newImages.length) {
        _newImages[index] = selected;
      } else {
        _existingImages.removeAt(index - _newImages.length);
        _newImages.add(selected);
      }
      _photoCategories[selected.path] = category;
      _restoreLeadKey(leadKey == oldKey ? selected.path : leadKey);
    });
    _scheduleDraft();
  }

  void _removeImage(int index) {
    final leadKey = _currentLeadKey;
    setState(() {
      if (index < _newImages.length) {
        _photoCategories.remove(_newImages[index].path);
        _newImages.removeAt(index);
      } else {
        _photoCategories.remove(_existingImages[index - _newImages.length]);
        _existingImages.removeAt(index - _newImages.length);
      }
      _restoreLeadKey(leadKey);
    });
    _scheduleDraft();
  }

  List<String> get _photoKeys => [
    ..._newImages.map((image) => image.path),
    ..._existingImages,
  ];
  String? get _currentLeadKey => _photoKeys.isEmpty
      ? null
      : _photoKeys[_leadImageIndex.clamp(0, _photoKeys.length - 1)];
  void _restoreLeadKey(String? key) => _leadImageIndex = key == null
      ? 0
      : _photoKeys.indexOf(key).clamp(0, 1000);

  void _showImageMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _openLocationPicker() async {
    FocusScope.of(context).unfocus();

    final position = context.read<LocationProvider?>()?.position;
    // This is only the map camera's starting point, never a submitted location.
    final latitude =
        double.tryParse(_latController.text.trim()) ??
        position?.latitude ??
        48.137154;
    final longitude =
        double.tryParse(_lngController.text.trim()) ??
        position?.longitude ??
        11.576124;

    final selection = await Navigator.push<RestaurantLocationSelection>(
      context,
      MaterialPageRoute(
        builder: (_) => RestaurantLocationPickerScreen(
          initialLatitude: latitude,
          initialLongitude: longitude,
          initialAddress: _addressController.text.trim(),
          initialCity: _cityController.text.trim(),
          initialCountry: _countryController.text.trim(),
          hasInitialSelection:
              _latController.text.isNotEmpty && _lngController.text.isNotEmpty,
        ),
      ),
    );

    if (selection == null || !mounted) return;

    setState(() {
      if (selection.address.isNotEmpty) {
        _addressController.text = selection.address;
      }
      if (selection.city.isNotEmpty) {
        _cityController.text = selection.city;
      }
      if (selection.country.isNotEmpty) {
        _countryController.text = selection.country;
      }
      _latController.text = selection.latitude.toStringAsFixed(6);
      _lngController.text = selection.longitude.toStringAsFixed(6);
    });
    _scheduleDraft();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Standort wurde zum Formular hinzugefügt.'),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleSubmit() async {
    if (context.read<OwnerRestaurantProvider>().isActionLoading) return;
    if (!_formKey.currentState!.validate()) return;
    if (_imageCount == 0) {
      _showImageMessage('Bitte mindestens ein Restaurantbild ausw\u00e4hlen.');
      return;
    }
    final latitude = double.tryParse(_latController.text);
    final longitude = double.tryParse(_lngController.text);
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      _showImageMessage(
        'Bitte den Restaurantstandort auf der Karte bestätigen.',
      );
      return;
    }
    if (widget.restaurant == null) {
      if (_signatureDishes.isEmpty) {
        _showImageMessage(
          'Bitte mindestens ein Signature-Gericht hinzufügen (maximal 3).',
        );
        return;
      }
      for (var i = 0; i < _signatureDishes.length; i++) {
        final error = validateSignaturePosition(
          (_signatureDishes[i]['signatureOrder'] as num?)?.toInt(),
          [
            for (var j = 0; j < _signatureDishes.length; j++)
              if (j != i)
                (
                  name: _signatureDishes[j]['name'] as String? ?? '',
                  position: (_signatureDishes[j]['signatureOrder'] as num?)
                      ?.toInt(),
                ),
          ],
        );
        if (error != null) {
          _showImageMessage('„${_signatureDishes[i]['name']}“: $error');
          return;
        }
      }
      if (!_photoCategories.containsValue('interior') ||
          !_photoCategories.containsValue('exterior')) {
        _showImageMessage(
          'Bitte mindestens ein Foto vom Innen- und Außenbereich hinzufügen.',
        );
        return;
      }
    }

    final provider = context.read<OwnerRestaurantProvider>();

    final payload = {
      ..._extra,
      'leadImageIndex': leadImageSubmissionIndex(
        _leadImageIndex,
        _newImages.length,
        _existingImages.length,
      ),
      'title': _titleController.text.trim(),
      'shortDescription': _shortDescController.text.trim().isNotEmpty
          ? _shortDescController.text.trim()
          : _titleController.text.trim(),
      'description': descriptionForSubmission(
        widget.restaurant?.description ?? '',
        _descController.text,
      ),
      'price': double.tryParse(_priceController.text.trim()) ?? 0.0,
      'existingImages': List<String>.from(_existingImages),
      'imageFiles': List<XFile>.from(_newImages),
      'photoCategories': [
        for (final image in _existingImages) _photoCategories[image] ?? 'other',
        for (final image in _newImages) _photoCategories[image.path] ?? 'other',
      ],
      if (widget.restaurant == null) 'signatureDishes': _signatureDishes,
      'location': {
        'address': _addressController.text.trim(),
        'city': _cityController.text.trim(),
        'country': _countryController.text.trim(),
        'latitude': latitude,
        'longitude': longitude,
      },
    };

    bool success;
    if (widget.isResubmission) {
      success = await provider.resubmitRestaurant(payload);
    } else if (widget.restaurant != null) {
      success = await provider.updateRestaurant(payload);
    } else {
      success = await provider.submitRestaurant(payload);
    }

    if (!mounted) return;

    if (success) {
      _submitted = true;
      _draftTimer?.cancel();
      if (_draftUserId != null) await RestaurantDraftStore.clear(_draftUserId!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.restaurant != null && !widget.isResubmission
                ? 'Restaurantangaben erfolgreich aktualisiert.'
                : 'Restaurant erfolgreich zur Genehmigung eingereicht.',
          ),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
      if (widget.isInitialSetup) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const OwnerWorkspaceScreen()),
          (route) => false,
        );
      } else {
        Navigator.pop(context);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Aktion fehlgeschlagen.'),
          backgroundColor: AppColors.badgeRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    AppSizes.init(context);
    final provider = context.watch<OwnerRestaurantProvider>();
    final isEditing = widget.restaurant != null && !widget.isResubmission;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Zurück',
          onPressed: provider.isActionLoading ? null : _leaveForm,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          isEditing
              ? 'Restaurant bearbeiten'
              : widget.isResubmission
              ? 'Erneut einreichen'
              : 'Restaurant erstellen',
          style: const TextStyle(
            color: AppColors.textDark,
            fontSize: AppFontSizes.title,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.white,
        actions: [
          if (widget.isInitialSetup)
            TextButton(
              onPressed: provider.isActionLoading ? null : _leaveForm,
              child: const Text(
                'Später',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: AppFontSizes.labelSmall,
                ),
              ),
            ),
        ],
      ),
      body: !_draftReady
          ? const Center(child: CircularProgressIndicator())
          : AbsorbPointer(
              absorbing: provider.isActionLoading,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Form(
                    key: _formKey,
                    onChanged: _scheduleDraft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.isResubmission &&
                            widget.restaurant?.rejectionReason != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 18),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.red.shade700,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Grund der Ablehnung durch Admin:',
                                        style: TextStyle(
                                          fontSize: AppFontSizes.smallPlus,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red.shade900,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        widget.restaurant!.rejectionReason!,
                                        style: TextStyle(
                                          fontSize: AppFontSizes.small,
                                          color: Colors.red.shade800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                        _buildSectionHeader('Basisinformationen'),
                        const SizedBox(height: 12),

                        _buildFieldLabel('Restaurantname'),
                        CustomTextField(
                          controller: _titleController,
                          hintText: 'z. B. Sonnengarten Restaurant',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Bitte Restaurantname eingeben'
                              : null,
                        ),

                        const SizedBox(height: 14),
                        _buildFieldLabel('Kurzbeschreibung'),
                        CustomTextField(
                          controller: _shortDescController,
                          hintText:
                              'Kurze Zusammenfassung für die Kartenansicht',
                        ),

                        const SizedBox(height: 14),
                        _buildFieldLabel('Detaillierte Beschreibung'),
                        TextFormField(
                          controller: _descController,
                          maxLines: 4,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Bitte Beschreibung eingeben'
                              : null,
                          decoration: InputDecoration(
                            hintText:
                                'Detaillierte Beschreibung Ihres Restaurants...',
                            hintStyle: AppTextStyles.body(
                              size: AppFontSizes.labelSmall,
                              color: AppColors.textGrey,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.all(14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.inputBorder,
                                width: 1.2,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),
                        _buildFieldLabel('Restaurantbilder'),
                        _buildRestaurantImagePicker(),

                        const SizedBox(height: 24),
                        _buildSectionHeader('Standort & Adresse'),
                        const SizedBox(height: 12),

                        OutlinedButton.icon(
                          onPressed: _openLocationPicker,
                          icon: const Icon(Icons.map_outlined, size: 20),
                          label: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Column(
                              children: [
                                Text(
                                  'Standort auf der Karte auswählen',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Adresse suchen oder direkt auf die Karte tippen',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: AppFontSizes.captionSmall,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        _buildFieldLabel('Straße & Hausnummer'),
                        CustomTextField(
                          controller: _addressController,
                          hintText: 'z. B. Marienplatz 1',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Bitte Adresse eingeben'
                              : null,
                        ),

                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildFieldLabel('Stadt'),
                                  CustomTextField(
                                    controller: _cityController,
                                    hintText: 'z. B. München',
                                    validator: (v) =>
                                        (v == null || v.trim().isEmpty)
                                        ? 'Bitte Stadt eingeben'
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildFieldLabel('Land'),
                                  CustomTextField(
                                    controller: _countryController,
                                    hintText: 'Deutschland',
                                    validator: (v) =>
                                        (v == null || v.trim().isEmpty)
                                        ? 'Bitte Land eingeben'
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),
                        Text(
                          _latController.text.isEmpty
                              ? 'Noch kein Standort bestätigt. Bitte Adresse suchen oder den Standort auf der Karte auswählen.'
                              : 'Restaurantstandort auf der Karte hinterlegt.',
                          style: AppTextStyles.body(size: AppFontSizes.small),
                        ),
                        if (widget.restaurant == null) ...[
                          const SizedBox(height: 24),
                          _buildSectionHeader('Signature-Gerichte'),
                          const SizedBox(height: 8),
                          const Text(
                            'Fügen Sie 1 bis 3 Signature-Gerichte hinzu. Jedes Gericht benötigt eine Beschreibung, einen Preis und mindestens ein eigenes Foto.',
                          ),
                          for (var i = 0; i < _signatureDishes.length; i++)
                            ListTile(
                              title: Text(
                                switch (_signatureDishes[i]['signatureOrder']) {
                                  final num position =>
                                    '$position. ${_signatureDishes[i]['name']}',
                                  _ =>
                                    '${_signatureDishes[i]['name']} (Position fehlt)',
                                },
                              ),
                              subtitle: Text(
                                plainDescription(
                                  _signatureDishes[i]['description'] as String,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _editSignatureDish(i),
                              trailing: IconButton(
                                tooltip: 'Gericht entfernen',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () {
                                  setState(() => _signatureDishes.removeAt(i));
                                  _scheduleDraft();
                                },
                              ),
                            ),
                          if (_signatureDishes.length < 3)
                            OutlinedButton.icon(
                              onPressed: _draftReady
                                  ? () => _editSignatureDish()
                                  : null,
                              icon: const Icon(Icons.add),
                              label: const Text('Signature-Gericht hinzufügen'),
                            ),
                          const Text(
                            'Ihr Entwurf wird automatisch gespeichert. Sie können später fortfahren.',
                          ),
                        ],

                        const SizedBox(height: 32),
                        RestaurantDetailsFields(
                          value: _extra,
                          onChange: (v) {
                            setState(() => _extra = v);
                            _scheduleDraft();
                          },
                        ),
                        if (_existingImages.isNotEmpty || _newImages.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: AppDropdown<int>(
                              value: _leadImageIndex.clamp(
                                0,
                                _existingImages.length + _newImages.length - 1,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Titelbild',
                              ),
                              items: List.generate(
                                _existingImages.length + _newImages.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text('Foto ${i + 1}'),
                                ),
                              ),
                              onChanged: (v) =>
                                  setState(() => _leadImageIndex = v ?? 0),
                            ),
                          ),
                        const SizedBox(height: 24),
                        CustomButton(
                          text: isEditing
                              ? 'Änderungen speichern'
                              : widget.isResubmission
                              ? 'Erneut zur Genehmigung einreichen'
                              : 'Restaurant zur Genehmigung einreichen',
                          isLoading: provider.isActionLoading,
                          onPressed: _handleSubmit,
                        ),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: AppFontSizes.button,
        fontWeight: FontWeight.bold,
        color: AppColors.textDark,
      ),
    );
  }

  Widget _buildRestaurantImagePicker() {
    final keys = [..._newImages.map((image) => image.path), ..._existingImages];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Restaurantfotos getrennt von Gerichtsfotos hochladen. Innen- und Außenbereich benötigen jeweils mindestens ein Foto; weitere Bereiche sind optional.',
        ),
        for (final category in _photoLabels.entries) ...[
          const SizedBox(height: 12),
          _buildFieldLabel(category.value),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < keys.length; i++)
                if ((_photoCategories[keys[i]] ?? 'other') == category.key)
                  SizedBox(
                    width: 140,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 100,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _buildImageAt(i),
                                Positioned(
                                  right: 4,
                                  top: 4,
                                  child: _ImageActionButton(
                                    icon: Icons.close,
                                    compact: true,
                                    onTap: () => _removeImage(i),
                                  ),
                                ),
                                Positioned(
                                  left: 4,
                                  bottom: 4,
                                  child: _ImageActionButton(
                                    icon: Icons.edit,
                                    compact: true,
                                    onTap: () => _replaceImage(i),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        AppDropdown<String>(
                          value: category.key,
                          items: [
                            for (final item in _photoLabels.entries)
                              DropdownMenuItem(
                                value: item.key,
                                child: Text(
                                  item.value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            if (_photoCategories.values
                                    .where((item) => item == value)
                                    .length >=
                                4) {
                              _showImageMessage(
                                'Maximal 4 Bilder pro Bereich.',
                              );
                              return;
                            }
                            setState(() => _photoCategories[keys[i]] = value);
                            _scheduleDraft();
                          },
                        ),
                      ],
                    ),
                  ),
              if (_photoCategories.values
                      .where((value) => value == category.key)
                      .length <
                  4)
                OutlinedButton.icon(
                  onPressed: _draftReady
                      ? () => _pickRestaurantImages(category.key)
                      : null,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Foto hinzufügen'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        const Text(
          'Bis zu 4 Fotos pro Bereich. Gerichtsfotos fügen Sie beim jeweiligen Signature-Gericht hinzu.',
        ),
      ],
    );
  }

  Widget _buildImageAt(int index) {
    if (index < _newImages.length) {
      return Image.file(
        File(_newImages[index].path),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _BrokenImagePlaceholder(),
      );
    }
    return Image.network(
      _existingImages[index - _newImages.length],
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const _BrokenImagePlaceholder(),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: AppFontSizes.smallPlus,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
    );
  }
}

class _ImageActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool compact;

  const _ImageActionButton({
    required this.icon,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(compact ? 5 : 7),
          child: Icon(icon, size: compact ? 15 : 18, color: Colors.white),
        ),
      ),
    );
  }
}

class _BrokenImagePlaceholder extends StatelessWidget {
  const _BrokenImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFFF3F4F6),
      child: Center(
        child: Icon(Icons.broken_image_outlined, color: AppColors.textGrey),
      ),
    );
  }
}
