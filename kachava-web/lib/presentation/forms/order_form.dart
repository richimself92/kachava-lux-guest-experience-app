import 'package:flutter/material.dart';

import '../../application/portal_controller.dart';
import '../../core/i18n/l10n.dart';
import '../../core/theme/kachava_colors.dart';
import '../../core/theme/kachava_theme.dart';
import '../../data/guest_api.dart';
import '../../domain/catalog.dart';
import '../../domain/forms.dart';
import '../../domain/service_questions.dart';
import '../../domain/json_read.dart';
import '../common/widgets.dart';
import 'form_scaffold.dart';
import 'question_fields.dart';
import 'order_consent.dart';
import 'order_item_rows.dart';

/// ORDER: search + category filter, items by category (OZ items by
/// portions × oz), sticky total, Review → Order.
class OrderForm extends StatefulWidget {
  const OrderForm({
    super.key,
    required this.controller,
    required this.service,
    required this.title,
  });

  final PortalController controller;
  final CatalogService service;
  final String title;

  @override
  State<OrderForm> createState() => _OrderFormState();
}

class _OrderFormState extends State<OrderForm> {
  late final OrderCart _cart;
  int _page = 0;
  bool _ageOk = false;
  bool _busy = false;
  String? _error;
  bool _showIssues = false;
  String _query = '';
  String? _category;

  String get _draftKey => 'section:${widget.service.section}';

  String get _subsKey => '${widget.service.id}:substitutions';

  @override
  void initState() {
    super.initState();
    final draft = widget.controller.readDraft(_draftKey);
    final subs = draft?[_subsKey];
    _cart = OrderCart.restore(
      widget.service,
      lines: widget.controller.stay?.larderOrders ?? const [],
      draft: asJson(draft?[widget.service.id]),
      substitutions: subs is bool ? subs : null,
    );
  }

  void _saveAndExit() {
    widget.controller.saveDraft(_draftKey, {
      widget.service.id: _cart.toDraft(),
      if (_cart.substitutions != null) _subsKey: _cart.substitutions,
    });
    Navigator.of(context).pop();
  }

  Future<void> _submit() async {
    final l10n = widget.controller.l10n;
    final ageMissing = widget.service.ageConfirmationRequired && !_ageOk;
    final answersMissing = missingAnswers(
            bookingQuestions(widget.service.questions), _cart.answers)
        .isNotEmpty;
    if (ageMissing || answersMissing || _cart.issues.isNotEmpty) {
      setState(() => _showIssues = true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.controller.saveOrder(_cart.toPayload());
    if (!mounted) return;
    switch (result) {
      case ApiOk():
        widget.controller.clearDraft(_draftKey);
        Navigator.of(context).pop();
        showPortalToast(context, l10n.orderSent);
      case ApiFailed():
        setState(() {
          _busy = false;
          _error = failureMessage(l10n, result);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.controller.l10n;
    return _page == 0 ? _pickPage(l10n) : _reviewPage(l10n);
  }

  Widget _pickPage(L10n l10n) {
    final totalLabel = widget.service.mixersPerBottle != null
        ? l10n.bottlesAndMixers(
            _cart.bottles, _cart.mixers, l10n.money(_cart.total))
        : _cart.isQuoted
            ? l10n.itemsSelected(_cart.count)
            : l10n.itemsTotal(_cart.count, l10n.money(_cart.total));
    return FormScaffold(
      l10n: l10n,
      title: widget.title,
      page: 0,
      pages: 2,
      primaryLabel: l10n.review,
      onPrimary: _cart.isEmpty ? null : () => setState(() => _page = 1),
      secondaryLabel: l10n.saveExit,
      onSecondary: _saveAndExit,
      bottomTop: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          liveRegion: true,
          child: Text(totalLabel,
              key: const Key('order-total'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  fontFeatures: KachavaTheme.tabular)),
        ),
      ),
      children: _pickList(l10n),
    );
  }

  Widget _reviewPage(L10n l10n) {
    return FormScaffold(
      l10n: l10n,
      title: widget.title,
      page: 1,
      pages: 2,
      busy: _busy,
      error: _error,
      onRetry: _submit,
      onBack: () => setState(() => _page = 0),
      primaryLabel: l10n.actionOrder,
      onPrimary: _submit,
      children: [
        Text(l10n.review, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final item in widget.service.items)
          if (_cart.quantityOf(item.id) > 0) _reviewLine(item),
        const Divider(),
        if (!l10n.text(widget.service.pricing.note).trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(l10n.text(widget.service.pricing.note),
                key: const Key('order-quote-note')),
          ),
        if (widget.service.questions.isNotEmpty)
          QuestionFields(
            l10n: l10n,
            questions: bookingQuestions(widget.service.questions),
            answers: _cart.answers,
            showIssues: _showIssues,
            onChanged: (a) => setState(() => _cart.answers = a),
          ),
        if (!_cart.isQuoted)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.total,
                style: const TextStyle(fontWeight: FontWeight.w500)),
            trailing: Text(l10n.money(_cart.total),
                style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 16,
                    fontFeatures: KachavaTheme.tabular)),
          ),
        if (widget.service.ageConfirmationRequired) _ageCheck(l10n),
        OrderConsent(
          l10n: l10n,
          cart: _cart,
          showIssues: _showIssues,
          onSubstitutions: (v) => setState(() => _cart.substitutions = v),
          onTerms: (v) => setState(() => _cart.termsAccepted = v),
        ),
      ],
    );
  }

  Widget _ageCheck(L10n l10n) => CheckboxListTile(
        key: const Key('age-check'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _ageOk,
        onChanged: (v) => setState(() => _ageOk = v ?? false),
        title: Text(l10n.ageConfirm),
        subtitle: _showIssues && !_ageOk
            ? IssueText(l10n.issue(FormIssue.ageRequired))
            : null,
      );

  List<Widget> _pickList(L10n l10n) {
    if (widget.service.items.isEmpty) {
      return [OneLineState(message: l10n.noItems)];
    }
    final groups = _cart.groupsFor(query: _query, category: _category);
    return [
      OrderFilterBar(
        l10n: l10n,
        categories: _cart.categories,
        category: _category,
        onQuery: (q) => setState(() => _query = q),
        onCategory: (c) => setState(() => _category = c),
      ),
      const SizedBox(height: 8),
      if (groups.isEmpty) OneLineState(message: l10n.noResults),
      for (final MapEntry(key: category, value: items) in groups.entries) ...[
        if (widget.service.categoryCovers[category] case final cover?)
          Padding(
            key: Key('order-cover-$category'),
            padding: const EdgeInsets.only(top: 12),
            child: ServicePhoto(image: cover, l10n: l10n, aspectRatio: 3),
          ),
        if (category.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(l10n.categoryText(category),
                style: Theme.of(context).textTheme.titleMedium),
          ),
        if (items.every(_cart.isMixer)) _mixersHeader(l10n),
        for (final item in items) _itemRow(l10n, item),
      ],
    ];
  }

  Widget _itemRow(L10n l10n, CatalogItem item) {
    if (item.byWeight) {
      return OzItemRow(
        l10n: l10n,
        item: item,
        pricePerOz: _cart.unitPrice(item),
        portions: _cart.quantityOf(item.id),
        oz: _cart.ozOf(item),
        onPortions: (v) => setState(() => _cart.set(item.id, v)),
        onOz: (v) => setState(() => _cart.setOz(item.id, v)),
      );
    }
    final mixer = _cart.isMixer(item);
    return OrderItemRow(
      l10n: l10n,
      item: item,
      price: mixer ? null : _cart.unitPrice(item),
      quantity: _cart.quantityOf(item.id),
      max: _cart.maxFor(item),
      onQuantity: (v) => setState(() => _cart.set(item.id, v)),
    );
  }

  /// "Each bottle includes 6 mixers…" and "3 of 6 selected".
  Widget _mixersHeader(L10n l10n) => Padding(
        key: const Key('order-mixers'),
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.mixersNote(widget.service.mixersPerBottle!),
                style: const TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: KachavaColors.brand)),
            Semantics(
              liveRegion: true,
              child: Text(
                  l10n.mixersSelected(_cart.mixers, _cart.mixerAllowance),
                  key: const Key('order-mixers-count'),
                  style: const TextStyle(fontSize: 14)),
            ),
          ],
        ),
      );

  Widget _reviewLine(CatalogItem item) {
    final l10n = widget.controller.l10n;
    final total = _cart.lineTotal(item);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.orderLine(
          _cart.quantityOf(item.id), l10n.text(item.name),
          oz: item.byWeight ? _cart.ozOf(item) : null)),
      trailing: Text(
          total == null || _cart.isMixer(item) ? '' : l10n.money(total),
          style: const TextStyle(fontFeatures: KachavaTheme.tabular)),
    );
  }
}
