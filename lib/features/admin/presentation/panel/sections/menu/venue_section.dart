import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/features/admin/data/models/menu.dart';
import 'package:prro/features/admin/data/panel/panel_models.dart';
import 'package:prro/features/admin/domain/repositories/menu_repository_i.dart';
import 'package:prro/features/admin/presentation/panel/panel_theme.dart';
import 'package:prro/features/admin/presentation/panel/sections/menu/menu_widgets.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_dialogs.dart';
import 'package:prro/features/admin/presentation/panel/widgets/panel_widgets.dart';

/// The outlet as the public menu presents it: name and address, contacts,
/// the guest block (Wi-Fi, review link), opening hours, the languages of the
/// menu and the SEO bits. One form, one Save; the cover uploads at once.
class VenueSection extends StatefulWidget {
  const VenueSection({required this.outlet, super.key});

  final Outlet outlet;

  @override
  State<VenueSection> createState() => _VenueSectionState();
}

class _VenueSectionState extends State<VenueSection> with MenuTreeLoader {
  @override
  int get outletId => widget.outlet.id;

  @override
  Widget build(BuildContext context) {
    return treeView(
      (tree) =>
          _VenueForm(outletId: outletId, venue: tree.venue, onSaved: reload),
    );
  }
}

class _VenueForm extends StatefulWidget {
  const _VenueForm({
    required this.outletId,
    required this.venue,
    required this.onSaved,
  });

  final int outletId;
  final Venue venue;
  final Future<void> Function() onSaved;

  @override
  State<_VenueForm> createState() => _VenueFormState();
}

class _VenueFormState extends State<_VenueForm> {
  final _formKey = GlobalKey<FormState>();
  late final MenuRepositoryI _repo = context.read<MenuRepositoryI>();

  MenuLocale _locale = MenuLocale.uk;
  late final Venue _v = widget.venue;
  late final _name = TextEditingController(text: _v.name);
  late final _slug = TextEditingController(text: _v.slug);
  late final _description = LocalizedControllers(_v.description);
  late final _street = LocalizedControllers(_v.street);
  late final _city = LocalizedControllers(_v.city);
  late final _postal = TextEditingController(text: _v.postalCode);
  late final _lat = TextEditingController(text: _v.latitude?.toString());
  late final _lng = TextEditingController(text: _v.longitude?.toString());
  late final _priceRange = TextEditingController(text: _v.priceRange);
  late final _phone = TextEditingController(text: _v.phone);
  late final _instagram = TextEditingController(text: _v.instagramUrl);
  late final _maps = TextEditingController(text: _v.googleMapsUrl);
  late final _review = TextEditingController(text: _v.googleReviewUrl);
  late final _wifiSsid = TextEditingController(text: _v.wifiSsid);
  late final _wifiPassword = TextEditingController(text: _v.wifiPassword);
  late final _verification = TextEditingController(
    text: _v.googleSiteVerification,
  );
  late final Map<Weekday, DayHours> _hours = {
    for (final day in Weekday.values) day: _v.hoursOf(day),
  };
  late final Set<MenuLocale> _locales = {..._v.enabledLocales};
  late String? _coverUrl = _v.coverUrl;

  bool _busy = false;
  bool _coverBusy = false;

  List<TextEditingController> get _plain => [
    _name,
    _slug,
    _postal,
    _lat,
    _lng,
    _priceRange,
    _phone,
    _instagram,
    _maps,
    _review,
    _wifiSsid,
    _wifiPassword,
    _verification,
  ];

  @override
  void dispose() {
    for (final c in _plain) {
      c.dispose();
    }
    _description.dispose();
    _street.dispose();
    _city.dispose();
    super.dispose();
  }

  /// Whether the slug is part of the menu's address right now: only when the
  /// box has several outlets and the domain's root lists them.
  String get _slugHelp {
    final url = _v.publicUrl;
    final domain = url == null ? null : Uri.tryParse(url)?.host;
    if (!_v.multiOutlet) {
      return 'Латиниця, цифри й дефіс. Поки точка одна, меню відкривається '
          'з кореня ${domain ?? 'домену'}; шлях знадобиться для другої точки.';
    }
    return 'Латиниця, цифри й дефіс. Меню точки: '
        '${domain ?? 'домен'}/<шлях>. Після друку QR-кодів не змінюйте: '
        'старі наліпки перестануть працювати.';
  }

  static String? _text(TextEditingController c) {
    final text = c.text.trim();
    return text.isEmpty ? null : text;
  }

  static double? _number(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  static String? Function(String?) _range(double min, double max) => (value) {
    final text = (value ?? '').trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final number = double.tryParse(text);
    if (number == null || number < min || number > max) {
      return 'Число від $min до $max';
    }
    return null;
  };

  static String? _url(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || !uri.hasAuthority || !uri.isScheme('https')) {
      return 'Посилання має починатися з https://';
    }
    return null;
  }

  Future<void> _pickTime(Weekday day, {required bool opens}) async {
    final hours = _hours[day]!;
    final current = (opens ? hours.opens : hours.closes) ?? '09:00';
    final parts = current.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 9,
        minute: int.tryParse(parts.last) ?? 0,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    final text =
        '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    setState(
      () => _hours[day] = DayHours(
        closed: false,
        opens: opens ? text : hours.opens,
        closes: opens ? hours.closes : text,
      ),
    );
  }

  String? _hoursProblem() {
    for (final day in Weekday.values) {
      final hours = _hours[day]!;
      if (!hours.closed && (hours.opens == null || hours.closes == null)) {
        return '${day.label}: вкажіть час відкриття й закриття';
      }
    }
    return null;
  }

  Future<void> _save() async {
    // The city is required in Ukrainian, which may not be the open tab.
    final noCity = _city[MenuLocale.uk].text.trim().isEmpty;
    if (noCity) setState(() => _locale = MenuLocale.uk);
    final problem =
        _hoursProblem() ?? (noCity ? 'Вкажіть місто українською' : null);
    final valid = _formKey.currentState!.validate();
    if (problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: PanelColors.danger, content: Text(problem)),
      );
    }
    if (!valid || problem != null) return;
    setState(() => _busy = true);
    final venue = Venue(
      slug: _slug.text.trim(),
      name: _name.text.trim(),
      description: _description.value,
      street: _street.value,
      city: _city.value,
      postalCode: _text(_postal),
      latitude: _number(_lat),
      longitude: _number(_lng),
      phone: _text(_phone),
      instagramUrl: _text(_instagram),
      googleMapsUrl: _text(_maps),
      googleReviewUrl: _text(_review),
      priceRange: _text(_priceRange),
      openingHours: _hours,
      enabledLocales: _locales,
      wifiSsid: _text(_wifiSsid),
      wifiPassword: _text(_wifiPassword),
      googleSiteVerification: _text(_verification),
    );
    final ok = await runAction(
      context,
      () => _repo.updateVenue(widget.outletId, venue),
      success: 'Налаштування закладу збережено',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) await widget.onSaved();
  }

  Future<void> _pickCover() async {
    setState(() => _coverBusy = true);
    await runAction(context, () async {
      final file = await pickMenuImage();
      if (file == null) return;
      final url = await _repo.uploadVenueCover(widget.outletId, file);
      if (mounted) setState(() => _coverUrl = url);
    });
    if (mounted) setState(() => _coverBusy = false);
  }

  Future<void> _removeCover() async {
    setState(() => _coverBusy = true);
    final ok = await runAction(
      context,
      () => _repo.deleteVenueCover(widget.outletId),
    );
    if (!mounted) return;
    setState(() {
      _coverBusy = false;
      if (ok) _coverUrl = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final padding = sectionPaddingOf(context);
    return Form(
      key: _formKey,
      child: ListView(
        padding: padding,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The address on its own line above the buttons when the
                  // row is too narrow for all three (a phone).
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final address = Text(
                        widget.venue.publicUrl ?? '',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: PanelColors.muted),
                      );
                      final buttons = [
                        OpenMenuButton(widget.venue.publicUrl),
                        _saveButton(),
                      ];
                      if (constraints.maxWidth < 560) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            address,
                            const SizedBox(height: 8),
                            Wrap(spacing: 8, runSpacing: 8, children: buttons),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: address),
                          buttons[0],
                          const SizedBox(width: 8),
                          buttons[1],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _card('Заклад', [
                    _row([
                      TextFormField(
                        controller: _name,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Назва закладу',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Обов’язкове поле'
                            : null,
                      ),
                      TextFormField(
                        controller: _slug,
                        validator: validateSlug,
                        decoration: InputDecoration(
                          labelText: 'Шлях точки (slug)',
                          helperText: _slugHelp,
                          helperMaxLines: 3,
                        ),
                      ),
                    ]),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: LocaleSwitch(
                        selected: _locale,
                        enabled: _locales,
                        onChanged: (l) => setState(() => _locale = l),
                      ),
                    ),
                    TextFormField(
                      key: ValueKey('description-$_locale'),
                      controller: _description[_locale],
                      maxLength: 300,
                      minLines: 2,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Короткий опис',
                        helperText:
                            'Для meta description, соцмереж і schema.org. '
                            '1–2 речення.',
                      ),
                    ),
                    _row([
                      TextFormField(
                        key: ValueKey('street-$_locale'),
                        controller: _street[_locale],
                        maxLength: 120,
                        decoration: InputDecoration(
                          labelText: 'Вулиця, будинок (${_locale.short})',
                        ),
                      ),
                      TextFormField(
                        key: ValueKey('city-$_locale'),
                        controller: _city[_locale],
                        maxLength: 60,
                        decoration: InputDecoration(
                          labelText: 'Місто (${_locale.short})',
                        ),
                        validator: (v) =>
                            _locale.isDefault && (v ?? '').trim().isEmpty
                            ? 'Обов’язкове поле'
                            : null,
                      ),
                    ]),
                    _row([
                      TextFormField(
                        controller: _postal,
                        maxLength: 10,
                        decoration: const InputDecoration(labelText: 'Індекс'),
                      ),
                      TextFormField(
                        controller: _lat,
                        validator: _range(-90, 90),
                        decoration: const InputDecoration(
                          labelText: 'Широта (lat)',
                        ),
                      ),
                      TextFormField(
                        controller: _lng,
                        validator: _range(-180, 180),
                        decoration: const InputDecoration(
                          labelText: 'Довгота (lng)',
                        ),
                      ),
                      TextFormField(
                        controller: _priceRange,
                        maxLength: 10,
                        decoration: const InputDecoration(
                          labelText: 'Рівень цін',
                          hintText: '₴₴',
                        ),
                      ),
                    ]),
                  ]),
                  _card('Контакти', [
                    _row([
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Телефон',
                          hintText: '+380 67 123 45 67',
                        ),
                      ),
                      TextFormField(
                        controller: _instagram,
                        validator: _url,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Instagram',
                          hintText: 'https://instagram.com/…',
                        ),
                      ),
                      TextFormField(
                        controller: _maps,
                        validator: _url,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Google Maps',
                          hintText: 'https://maps.app.goo.gl/…',
                        ),
                      ),
                    ]),
                  ]),
                  _card(
                    'Для гостей',
                    subtitle:
                        'Показується внизу меню. Якщо поле порожнє, блок не '
                        'показується.',
                    [
                      _row([
                        TextFormField(
                          controller: _wifiSsid,
                          maxLength: 64,
                          decoration: const InputDecoration(
                            labelText: 'Wi-Fi: назва мережі',
                          ),
                        ),
                        TextFormField(
                          controller: _wifiPassword,
                          maxLength: 64,
                          decoration: const InputDecoration(
                            labelText: 'Wi-Fi: пароль',
                            helperText: 'Гості скопіюють його однією кнопкою',
                          ),
                        ),
                      ]),
                      TextFormField(
                        controller: _review,
                        validator: _url,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Посилання на відгук у Google',
                          hintText: 'https://g.page/r/…/review',
                          helperText:
                              'Бізнес-профіль Google → «Попросити відгуки» → '
                              'скопіювати посилання',
                        ),
                      ),
                    ],
                  ),
                  _card('Години роботи', [
                    for (final day in Weekday.values) _hoursRow(day),
                  ]),
                  _card(
                    'Мови меню',
                    subtitle:
                        'Українська увімкнена завжди. Вимкнена мова віддає 404 '
                        'і зникає з hreflang та sitemap; переклади '
                        'зберігаються.',
                    [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final locale in MenuLocale.values)
                            FilterChip(
                              label: Text(locale.label),
                              selected: _locales.contains(locale),
                              onSelected: locale.isDefault
                                  ? null
                                  : (on) => setState(
                                      () => on
                                          ? _locales.add(locale)
                                          : _locales.remove(locale),
                                    ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  _card('SEO та соцмережі', [
                    TextFormField(
                      controller: _verification,
                      maxLength: 100,
                      decoration: const InputDecoration(
                        labelText: 'Google Search Console: код верифікації',
                        helperText:
                            'Лише значення content з meta-тега '
                            'google-site-verification',
                      ),
                    ),
                    const Text(
                      'Обкладинка для Open Graph (фото закладу)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    // Image and controls side by side when there is room,
                    // stacked on a phone.
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final controls = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Буде обрізана до 1200×630. JPG, PNG або WebP '
                              'до 10 МБ. Зберігається одразу.',
                              style: TextStyle(
                                fontSize: 12,
                                color: PanelColors.muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                FilledButton.tonalIcon(
                                  onPressed: _coverBusy ? null : _pickCover,
                                  icon: const Icon(
                                    Icons.upload_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    _coverUrl == null
                                        ? 'Завантажити'
                                        : 'Замінити',
                                  ),
                                ),
                                if (_coverUrl != null)
                                  TextButton(
                                    onPressed: _coverBusy ? null : _removeCover,
                                    child: const Text('Прибрати'),
                                  ),
                              ],
                            ),
                          ],
                        );
                        final image = MenuImage(
                          _coverUrl,
                          size: 105,
                          width: 200,
                        );
                        if (constraints.maxWidth < 420) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              image,
                              const SizedBox(height: 12),
                              controls,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            image,
                            const SizedBox(width: 16),
                            Expanded(child: controls),
                          ],
                        );
                      },
                    ),
                  ]),
                  Align(alignment: Alignment.centerRight, child: _saveButton()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _saveButton() => FilledButton.icon(
    onPressed: _busy ? null : _save,
    icon: _busy
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : const Icon(Icons.save_outlined, size: 18),
    label: const Text('Зберегти'),
  );

  Widget _card(String title, List<Widget> children, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: PanelCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: title),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: PanelColors.muted),
              ),
            ],
            const SizedBox(height: 12),
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              child,
            ],
          ],
        ),
      ),
    );
  }

  /// Fields side by side when there is room, stacked on a narrow screen.
  Widget _row(List<Widget> fields) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, f) in fields.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                f,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, f) in fields.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: f),
            ],
          ],
        );
      },
    );
  }

  Widget _hoursRow(Weekday day) {
    final hours = _hours[day]!;
    Widget time(String? value, {required bool opens}) => OutlinedButton.icon(
      onPressed: hours.closed ? null : () => _pickTime(day, opens: opens),
      icon: const Icon(Icons.schedule, size: 16),
      label: Text(
        hours.closed
            ? 'вихідний'
            : (value ?? (opens ? 'Відкриття' : 'Закриття')),
        style: const TextStyle(fontFeatures: kTabular),
      ),
    );
    final dayOff = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Вихідний', style: TextStyle(color: PanelColors.muted)),
        LabeledSwitch(
          label: 'Вихідний: ${day.label}',
          value: hours.closed,
          onChanged: (closed) => setState(
            () => _hours[day] = closed
                ? const DayHours(closed: true)
                : const DayHours(
                    closed: false,
                    opens: '09:00',
                    closes: '21:00',
                  ),
          ),
        ),
      ],
    );
    final times = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        time(hours.opens, opens: true),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('–'),
        ),
        time(hours.closes, opens: false),
      ],
    );
    final label = Text(
      day.label,
      style: const TextStyle(fontWeight: FontWeight.w600),
    );
    // One line on a wide card; on a phone the day and its switch share the
    // first line and the two times go under them.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: label),
                  dayOff,
                ],
              ),
              times,
            ],
          );
        }
        return Row(
          children: [
            SizedBox(width: 110, child: label),
            times,
            const Spacer(),
            dayOff,
          ],
        );
      },
    );
  }
}
