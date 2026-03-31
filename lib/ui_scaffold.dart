// Ready-to-paste Flutter scaffold for Blood Bank App (Instagram-style, Blood Red theme)
// Includes: Themed MaterialApp, Home Feed, Donors Nearby screen, mock data, reusable components
// TODO: Replace mock data with Firestore streams and integrate Firebase Auth/Cloud Functions

import 'package:flutter/material.dart';

void main() {
  runApp(BloodBankApp());
}

class BloodBankApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Blood Bank',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Color(0xFFC1121F),
        scaffoldBackgroundColor: Colors.white,
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: IconThemeData(color: Colors.black87),
          titleTextStyle: TextStyle(
            color: Colors.black87,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        textTheme: const TextTheme(
          titleLarge: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.black87,
          ),
        ),
        colorScheme:
            ColorScheme.fromSwatch().copyWith(secondary: Color(0xFFC1121F)),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Color(0xFFC1121F),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            minimumSize: Size.fromHeight(48),
          ),
        ),
      ),
      home: MainScaffold(),
    );
  }
}

class MainScaffold extends StatefulWidget {
  @override
  _MainScaffoldState createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _selectedIndex = 0;

  final List<Widget> _pages = [
    HomeFeed(),
    DonorsNearby(),
    PlaceholderWidget(text: 'Add Request'),
    RequestsPage(),
    ProfilePage()
  ];

  void _onNavTap(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: _pages[_selectedIndex]),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, -2))
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(
              icon: Icons.home,
              label: 'Home',
              index: 0,
              selected: _selectedIndex == 0,
              onTap: _onNavTap),
          _NavItem(
              icon: Icons.people,
              label: 'Donors',
              index: 1,
              selected: _selectedIndex == 1,
              onTap: _onNavTap),
          _AddRequestButton(onTap: () => _onNavTap(2)),
          _NavItem(
              icon: Icons.list,
              label: 'Requests',
              index: 3,
              selected: _selectedIndex == 3,
              onTap: _onNavTap),
          _NavItem(
              icon: Icons.person,
              label: 'Profile',
              index: 4,
              selected: _selectedIndex == 4,
              onTap: _onNavTap),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final bool selected;
  final Function(int) onTap;
  const _NavItem(
      {required this.icon,
      required this.label,
      required this.index,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? Color(0xFFC1121F) : Colors.black54;
    return GestureDetector(
      onTap: () => onTap(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 26),
          SizedBox(height: 4),
          Text(label, style: TextStyle(color: color, fontSize: 12)),
        ],
      ),
    );
  }
}

class _AddRequestButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddRequestButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64,
        height: 44,
        decoration: BoxDecoration(
          color: Color(0xFFC1121F),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: Color(0xFFC1121F).withOpacity(0.2),
                blurRadius: 8,
                offset: Offset(0, 4))
          ],
        ),
        child: Icon(Icons.add, color: Colors.white, size: 28),
      ),
    );
  }
}

class HomeFeed extends StatelessWidget {
  // Replace this list with a Firestore stream in production
  final List<Map<String, dynamic>> mockRequests = [
    {
      'name': 'City Hospital',
      'blood': 'O+',
      'units': 2,
      'urgency': 'high',
      'distance': 1.8,
      'time': '10m ago',
    },
    {
      'name': 'Ravi Kumar',
      'blood': 'B-',
      'units': 1,
      'urgency': 'medium',
      'distance': 3.2,
      'time': '40m ago',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
          child: Row(
            children: [
              Expanded(
                  child: Text('Bengaluru',
                      style: Theme.of(context).appBarTheme.titleTextStyle)),
              CircleAvatar(
                  radius: 20,
                  backgroundImage: AssetImage('assets/avatar_placeholder.png')),
            ],
          ),
        ),
        SizedBox(height: 8),
        _StockScroller(),
        SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Expanded(
                  child: ElevatedButton(
                      onPressed: () {}, child: Text('Request Blood'))),
              SizedBox(width: 12),
              OutlinedButton(
                onPressed: () {},
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  side: BorderSide(color: Color(0xFFC1121F)),
                  minimumSize: Size(0, 48),
                ),
                child: Text('Donate Blood',
                    style: TextStyle(color: Color(0xFFC1121F))),
              ),
            ],
          ),
        ),
        SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: mockRequests.length,
            separatorBuilder: (_, __) => SizedBox(height: 12),
            itemBuilder: (context, i) => RequestCard(data: mockRequests[i]),
          ),
        ),
      ],
    );
  }
}

class _StockScroller extends StatelessWidget {
  final List<Map<String, dynamic>> stocks = [
    {'group': 'A+', 'units': 10},
    {'group': 'A-', 'units': 2},
    {'group': 'B+', 'units': 6},
    {'group': 'O+', 'units': 1},
    {'group': 'AB+', 'units': 4},
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 104,
      child: ListView.separated(
        padding: EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: stocks.length,
        separatorBuilder: (_, __) => SizedBox(width: 12),
        itemBuilder: (context, i) {
          final s = stocks[i];
          final low = (s['units'] as int) <= 2;
          return Container(
            width: 120,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                    color: Colors.black12, blurRadius: 6, offset: Offset(0, 2))
              ],
            ),
            padding: EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['group'],
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F1724))),
                Spacer(),
                Row(
                  children: [
                    Text('${s['units']} units',
                        style: TextStyle(fontSize: 13, color: Colors.black54)),
                    Spacer(),
                    if (low)
                      Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: Color(0xFFC1121F),
                            borderRadius: BorderRadius.circular(20)),
                        child: Text('Low',
                            style:
                                TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                  ],
                )
              ],
            ),
          );
        },
      ),
    );
  }
}

class RequestCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const RequestCard({required this.data});

  Color _urgencyColor(String u) {
    switch (u) {
      case 'high':
        return Color(0xFFC1121F);
      case 'medium':
        return Color(0xFFF59E0B);
      default:
        return Color(0xFF10B981);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6)]),
      padding: EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
              radius: 28,
              backgroundImage: AssetImage('assets/hospital_placeholder.png')),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Text(data['name'],
                            style: TextStyle(fontWeight: FontWeight.w700))),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: _urgencyColor(data['urgency']),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(data['urgency'].toString().toUpperCase(),
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    )
                  ],
                ),
                SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: Color(0xFFC1121F),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(data['blood'],
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                    ),
                    SizedBox(width: 8),
                    Text('${data['units']} units • ${data['distance']} km',
                        style: TextStyle(color: Colors.black54)),
                    Spacer(),
                    Text(data['time'],
                        style: TextStyle(color: Colors.black45, fontSize: 12)),
                  ],
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          // TODO: open chat / dial / navigation
                        },
                        child: Text('Contact Now'),
                      ),
                    ),
                    SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Color(0xFFC1121F)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                      child: Icon(Icons.share, color: Color(0xFFC1121F)),
                    )
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}

class DonorsNearby extends StatelessWidget {
  final List<Map<String, dynamic>> donors = [
    {'name': 'Anita Rao', 'blood': 'O+', 'distance': 1.2, 'eligible': true},
    {'name': 'Sunil Mehta', 'blood': 'A+', 'distance': 3.4, 'eligible': false},
    {'name': 'Fatima Khan', 'blood': 'B-', 'distance': 4.1, 'eligible': true},
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
          child: Row(
            children: [
              Expanded(
                  child: Text('Donors Nearby',
                      style: Theme.of(context).appBarTheme.titleTextStyle)),
              ToggleMapList(),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: donors.length,
            separatorBuilder: (_, __) => SizedBox(height: 12),
            itemBuilder: (context, i) => DonorListItem(data: donors[i]),
          ),
        )
      ],
    );
  }
}

class ToggleMapList extends StatefulWidget {
  @override
  _ToggleMapListState createState() => _ToggleMapListState();
}

class _ToggleMapListState extends State<ToggleMapList> {
  bool showMap = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => showMap = !showMap),
      child: Container(
        width: 120,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.black12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(showMap ? Icons.map : Icons.list,
                size: 18, color: Colors.black54),
            SizedBox(width: 8),
            Text(showMap ? 'Map' : 'List',
                style: TextStyle(
                    color: Colors.black54, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class DonorListItem extends StatelessWidget {
  final Map<String, dynamic> data;
  const DonorListItem({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 6)]),
      child: Row(
        children: [
          Stack(
            children: [
              CircleAvatar(
                  radius: 28,
                  backgroundImage: AssetImage('assets/avatar_placeholder.png')),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                      color: data['eligible'] ? Colors.green : Colors.grey,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2)),
                ),
              )
            ],
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Text(data['name'],
                            style: TextStyle(fontWeight: FontWeight.w700))),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: Color(0xFFC1121F),
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(data['blood'],
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                SizedBox(height: 6),
                Text('${data['distance']} km away',
                    style: TextStyle(color: Colors.black54)),
                SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: data['eligible'] ? () {} : null,
                        style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Color(0xFFC1121F)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                        child: Text(
                            data['eligible'] ? 'Request' : 'Not Eligible',
                            style: TextStyle(color: Color(0xFFC1121F))),
                      ),
                    ),
                    SizedBox(width: 8),
                    IconButton(onPressed: () {}, icon: Icon(Icons.more_vert)),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}

class RequestsPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Center(child: Text('Requests page - implement list or filters here'));
}

class ProfilePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
      child: Text('Profile page - implement user profile, badges & history'));
}

class PlaceholderWidget extends StatelessWidget {
  final String text;
  const PlaceholderWidget({required this.text});
  @override
  Widget build(BuildContext context) => Center(child: Text(text));
}
