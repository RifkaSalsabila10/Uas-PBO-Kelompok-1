const String kGroupName = 'Kelompok 1';
const String kClassName = '2 TRPL B';

class GroupMember {
  const GroupMember(this.name, this.nim);
  final String name;
  final String nim;
}

const List<GroupMember> kGroupMembers = <GroupMember>[
  GroupMember('M. Amiril Mukminin Azzaky', '1062546'),
  GroupMember('Rifka Salsabila', '1062555'),
];


const Set<String> kAdminEmails = <String>{
  'test1@polman.com',
};
