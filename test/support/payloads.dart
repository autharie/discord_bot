Map<String, Object?> takeAction({String id = 'i1'}) => {
  'id': 'incident.take',
  'label': 'Je prends',
  'style': 'primary',
  'method': 'POST',
  'path': '/platform/incidents/$id/take',
};

Map<String, Object?> resolveAction({String id = 'i1'}) => {
  'id': 'incident.resolve',
  'label': 'Résoudre',
  'style': 'success',
  'method': 'POST',
  'path': '/platform/incidents/$id/resolve',
  'form': {
    'title': "Résoudre l'incident",
    'fields': [
      {
        'name': 'summary',
        'label': 'Résumé',
        'kind': 'paragraph',
        'required': true,
        'max_length': 2000,
      },
      {
        'name': 'severity',
        'label': 'Sévérité',
        'kind': 'select',
        'required': true,
        'options': [
          {'value': 'sev1', 'label': 'SEV1'},
        ],
      },
    ],
  },
};

Map<String, Object?> incidentView({
  List<Map<String, Object?>>? actions,
  Map<String, Object?> links = const {},
}) => {
  'incident': {
    'id': 'i1',
    'number': 7,
    'title': 'Data plane muet',
    'severity': 'sev2',
    'state': 'open',
    'subject': {'kind': 'dataplane', 'id': 'dp1'},
    'signals': ['s1', 's2'],
    'opened_at': '2026-12-20T14:03:11Z',
  },
  'links': links,
  'actions': actions ?? [takeAction(), resolveAction()],
};

Map<String, Object?> signalView() => {
  'signal': {
    'id': 's1',
    'kind': 'dataplane.heartbeat_stale',
    'subject': {'kind': 'dataplane', 'id': 'dp1'},
    'dedup_key': 'k',
    'message': 'plus de battement depuis 5 min',
    'opened_at': '2026-12-20T14:03:11Z',
    'last_seen_at': '2026-12-20T14:03:11Z',
  },
  'actions': <Object?>[],
};

Map<String, Object?> timelineEntry() => {
  'id': 't1',
  'incident_id': 'i1',
  'at': '2026-12-20T14:05:00Z',
  'actor': 'operator-1',
  'kind': 'taken',
  'text': 'Pris en charge',
};

Map<String, Object?> pageView() => {
  'id': 'p1',
  'level': 1,
  'reason': {'signal': signalView()},
  'targets': [
    {'subject': 'operator-1', 'discord_user_id': '501'},
    {'subject': 'operator-2'},
  ],
  'escalate': false,
  'actions': <Object?>[],
};

Map<String, Object?> swapView() => {
  'id': 'w1',
  'role': 'secondary',
  'shift_starts_at': '2026-12-21T09:00:00Z',
  'shift_ends_at': '2026-12-28T09:00:00Z',
  'requester': {'subject': 'operator-1'},
  'target': {'subject': 'operator-2'},
  'state': 'pending',
  'created_at': '2026-12-20T14:03:11Z',
  'actions': <Object?>[],
};

Map<String, Object?> handover() => {
  'now': {
    'primary': {'subject': 'operator-1', 'discord_user_id': '501'},
    'shift_ends_at': '2026-12-28T09:00:00Z',
  },
  'previous': {
    'primary': {'subject': 'operator-2', 'discord_user_id': '502'},
    'shift_ends_at': '2026-12-21T09:00:00Z',
  },
  'open_incidents': [incidentView()],
  'open_signals': [signalView()],
  'quiet_sev3': <Object?>[],
  'postmortems_due': <Object?>[],
};

Map<String, Object?> eventOf(String type, Object? data, {int sequence = 1}) => {
  'id': 'e$sequence',
  'sequence': sequence,
  'type': type,
  'at': '2026-12-20T14:03:11Z',
  'data': data,
};
