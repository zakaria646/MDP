class VrfRoom {
  const VrfRoom({
    required this.id,
    required this.label,
    required this.unitCount,
  });

  final String id;
  final String label;
  final int unitCount;
}

const vrfRooms = <VrfRoom>[
  VrfRoom(id: 'a_v_room', label: 'A/V Room', unitCount: 1),
  VrfRoom(id: 'break_room', label: 'Break Room', unitCount: 1),
  VrfRoom(id: 'coffee', label: 'Coffee', unitCount: 3),
  VrfRoom(id: 'hr_office', label: 'HR Office', unitCount: 1),
  VrfRoom(id: 'it_office', label: 'IT Office', unitCount: 1),
  VrfRoom(id: 'meeting_office', label: 'Meeting Office', unitCount: 1),
  VrfRoom(id: 'office_1', label: 'Office 1', unitCount: 1),
  VrfRoom(id: 'office_2', label: 'Office 2', unitCount: 1),
  VrfRoom(id: 'president_office', label: 'President Office', unitCount: 1),
];
