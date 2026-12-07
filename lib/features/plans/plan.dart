import 'package:flutter/foundation.dart';

import '../../design_system/romanza_icon.dart';

enum PlanKind {
  date('Cita', RomanzaSymbol.heart),
  home('En casa', RomanzaSymbol.house),
  out('Salida', RomanzaSymbol.calendarDays),
  distance('A distancia', RomanzaSymbol.link);

  const PlanKind(this.label, this.icon);
  final String label;
  final RomanzaSymbol icon;
}

@immutable
class PlanDraft {
  const PlanDraft({
    required this.id,
    required this.title,
    required this.start,
    this.minutes = 60,
    this.kind = PlanKind.date,
    this.done = false,
  });
  final String id, title;
  final DateTime start;
  final int minutes;
  final PlanKind kind;
  final bool done;
  DateTime get end => start.add(Duration(minutes: minutes));
  PlanDraft completed() => PlanDraft(
    id: id,
    title: title,
    start: start,
    minutes: minutes,
    kind: kind,
    done: !done,
  );
}
