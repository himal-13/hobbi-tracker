import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

class HabitsListPage extends StatefulWidget {
  const HabitsListPage({super.key});

  @override
  _HabitsListPageState createState() => _HabitsListPageState();
}

class _HabitsListPageState extends State<HabitsListPage> {
  final List<Habit> _habits = [];
  late Box _habitBox;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initHive();
  }

  Future<void> _initHive() async {
    try {
      if (!Hive.isBoxOpen('habits')) {
        await Hive.openBox('habits');
      }
      _habitBox = Hive.box('habits');
      await _loadHabits();
    } catch (e) {
      debugPrint('Error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadHabits() async {
    final raw = _habitBox.get('habits', defaultValue: []);
    if (raw is List) {
      setState(() {
        _habits.clear();
        _habits.addAll(raw.map<Habit>((e) {
          if (e is Map) {
            return Habit.fromMap(Map<String, dynamic>.from(e));
          }
          return Habit.fromMap({});
        }).toList());
      });
    }
  }

  Future<void> _saveHabits() async {
    await _habitBox.put('habits', _habits.map((h) => h.toMap()).toList());
  }

  void _navigateToHabitDetail(Habit habit) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HabitDetailPage(
          habit: habit,
          onHabitUpdated: _loadHabits,
          onHabitDeleted: _deleteHabitFromList,
        ),
      ),
    );
  }

  void _navigateToAddHabit() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddEditHabitPage(
          onSave: _addHabit,
        ),
      ),
    );
  }


  Future<void> _addHabit(
    String name,
    String description,
    Color color,
    List<int> repeatDays,
    List<TimeOfDay> bestTimes,
  ) async {
    final habit = Habit(
      name: name,
      description: description,
      color: color,
      repeatDays: repeatDays,
      bestTimes: bestTimes,
    );
    setState(() => _habits.add(habit));
    await _saveHabits();
  }


  void _deleteHabit(String id) async {
    final index = _habits.indexWhere((habit) => habit.id == id);
    if (index != -1) {
      final deletedHabit = _habits[index];
      setState(() => _habits.removeAt(index));
      await _saveHabits();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Habit deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              setState(() => _habits.insert(index, deletedHabit));
              await _saveHabits();
            },
          ),
        ),
      );
    }
  }

  void _deleteHabitFromList(String id) {
    _deleteHabit(id);
    Navigator.pop(context);
  }

  Widget _buildHabitCard(Habit habit, int index) {
    final streak = _calculateStreak(habit);
    final todayCompletion = _isTodayCompleted(habit);

    return GestureDetector(
      onTap: () => _navigateToHabitDetail(habit),
      child: Container(
        margin: EdgeInsets.fromLTRB(16, index == 0 ? 16 : 8, 16, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header with quick action
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Color indicator
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: habit.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.psychology,
                      color: habit.color,
                      size: 28,
                    ),
                  ),
                  
                  const SizedBox(width: 16),
                  
                  // Habit info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          habit.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // Best times preview
                        if (habit.bestTimes.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Best times: ${habit.bestTimes.map((t) => _formatTime(t)).join(', ')}',
                              style: TextStyle(
                                color: habit.color,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  
                  // Quick complete button
                  GestureDetector(
                    onTap: () => _toggleTodayCompletion(habit),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: todayCompletion ? habit.color : Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: todayCompletion ? habit.color : Colors.grey[300]!,
                        ),
                      ),
                      child: Icon(
                        todayCompletion ? Icons.check : Icons.add,
                        color: todayCompletion ? Colors.white : Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            // Contribution grid preview (4x7 grid like GitHub)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        'Recent Activity',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      if (streak > 0)
                        Row(
                          children: [
                            Icon(
                              Icons.local_fire_department,
                              color: Colors.orange,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$streak days',
                              style: const TextStyle(
                                color: Colors.orange,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildContributionGrid(habit),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  Widget _buildContributionGrid(Habit habit) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Create a 4x7 grid (4 weeks, 7 days each)
    List<Widget> gridWidgets = [];
    
    // Find the most recent Sunday (or today if it's Sunday)
    DateTime startDate;
    if (today.weekday == DateTime.sunday) {
      startDate = today.subtract(const Duration(days: 27)); // 4 weeks back
    } else {
      // Go back to the most recent Sunday, then subtract 3 more weeks
      startDate = today.subtract(Duration(days: today.weekday))
          .subtract(const Duration(days: 21)); // 3 weeks back
    }
    
    // Build the grid (4 rows, 7 columns)
    for (int week = 0; week < 4; week++) {
      for (int day = 0; day < 7; day++) {
        final currentDate = startDate.add(Duration(days: week * 7 + day));
        final isToday = currentDate.year == today.year && 
                       currentDate.month == today.month && 
                       currentDate.day == today.day;
        final isFuture = currentDate.isAfter(today);
        final isCompleted = habit.completedDates.any((d) => 
          d.year == currentDate.year && 
          d.month == currentDate.month && 
          d.day == currentDate.day
        );
        
        gridWidgets.add(
          GestureDetector(
            onTap: isFuture ? null : () => _toggleDayCompletion(habit, currentDate),
            child: Tooltip(
              message: DateFormat('MMM dd, yyyy').format(currentDate),
              child: Container(
                width: 22,
                height: 22,
                margin: const EdgeInsets.all(1),
                decoration: BoxDecoration(
                  color: isCompleted 
                    ? habit.color 
                    : (isFuture ? Colors.grey[100] : Colors.grey[200]),
                  borderRadius: BorderRadius.circular(4),
                  border: isToday 
                    ? Border.all(color: habit.color, width: 2)
                    : null,
                ),
              ),
            ),
          ),
        );
      }
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Wrap(
          spacing: 2,
          runSpacing: 2,
          children: gridWidgets,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              width: 8,
              height: 8,
              color: Colors.grey[200],
              margin: const EdgeInsets.only(right: 4),
            ),
            Text(
              'Less',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 8,
              height: 8,
              color: habit.color.withOpacity(0.5),
              margin: const EdgeInsets.only(right: 4),
            ),
            Text(
              'More',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ],
    );
  }

  bool _isTodayCompleted(Habit habit) {
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    return habit.completedDates.any((d) => 
      d.year == todayKey.year && 
      d.month == todayKey.month && 
      d.day == todayKey.day
    );
  }

  Future<void> _toggleTodayCompletion(Habit habit) async {
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    final completionTime = TimeOfDay.fromDateTime(today);
    
    setState(() {
      if (_isTodayCompleted(habit)) {
        habit.completedDates.removeWhere((d) => 
          d.year == todayKey.year && 
          d.month == todayKey.month && 
          d.day == todayKey.day
        );
        habit.completionTimes.removeWhere((ct) => 
          ct.date.year == todayKey.year && 
          ct.date.month == todayKey.month && 
          ct.date.day == todayKey.day
        );
      } else {
        habit.completedDates.add(todayKey);
        habit.completionTimes.add(CompletionTime(
          date: todayKey,
          time: completionTime,
        ));
      }
    });
    
    await _saveHabits();
  }

  Future<void> _toggleDayCompletion(Habit habit, DateTime day) async {
    final dayKey = DateTime(day.year, day.month, day.day);
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    
    // Prevent clicking on future dates
    if (dayKey.isAfter(todayKey)) {
      return;
    }
    
    final completionTime = TimeOfDay.now();
    
    setState(() {
      if (habit.completedDates.any((d) => 
        d.year == dayKey.year && 
        d.month == dayKey.month && 
        d.day == dayKey.day
      )) {
        habit.completedDates.removeWhere((d) => 
          d.year == dayKey.year && 
          d.month == dayKey.month && 
          d.day == dayKey.day
        );
        habit.completionTimes.removeWhere((ct) => 
          ct.date.year == dayKey.year && 
          ct.date.month == dayKey.month && 
          ct.date.day == dayKey.day
        );
      } else {
        habit.completedDates.add(dayKey);
        habit.completionTimes.add(CompletionTime(
          date: dayKey,
          time: completionTime,
        ));
      }
    });
    
    await _saveHabits();
  }

  int _calculateStreak(Habit habit) {
    int streak = 0;
    DateTime current = DateTime.now();
    
    while (streak < 365) {
      final dayKey = DateTime(current.year, current.month, current.day);
      
      if (habit.completedDates.any((d) => 
        d.year == dayKey.year && 
        d.month == dayKey.month && 
        d.day == dayKey.day
      )) {
        streak++;
      } else {
        break;
      }
      
      current = current.subtract(const Duration(days: 1));
    }
    
    return streak;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Habit Tracker',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.analytics),
            onPressed: () {},
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _habits.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.psychology_outlined,
                        size: 80,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No habits yet',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Start building your routine',
                        style: TextStyle(
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _habits.length,
                  itemBuilder: (context, index) {
                    return _buildHabitCard(_habits[index], index);
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _navigateToAddHabit,
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }
}

class HabitDetailPage extends StatefulWidget {
  final Habit habit;
  final VoidCallback onHabitUpdated;
  final Function(String) onHabitDeleted;

  const HabitDetailPage({
    super.key,
    required this.habit,
    required this.onHabitUpdated,
    required this.onHabitDeleted,
  });

  @override
  _HabitDetailPageState createState() => _HabitDetailPageState();
}

class _HabitDetailPageState extends State<HabitDetailPage> {
  late Habit _habit;
  late Box _habitBox;

  @override
  void initState() {
    super.initState();
    _habit = Habit.fromMap(widget.habit.toMap());
    _initHive();
  }

  Future<void> _initHive() async {
    if (!Hive.isBoxOpen('habits')) {
      await Hive.openBox('habits');
    }
    _habitBox = Hive.box('habits');
  }

  Future<void> _updateHabit() async {
    final raw = _habitBox.get('habits', defaultValue: []);
    if (raw is List) {
      final habits = raw.map<Habit>((e) {
        if (e is Map) {
          return Habit.fromMap(Map<String, dynamic>.from(e));
        }
        return Habit.fromMap({});
      }).toList();
      
      final index = habits.indexWhere((h) => h.id == _habit.id);
      if (index != -1) {
        habits[index] = _habit;
        await _habitBox.put('habits', habits.map((h) => h.toMap()).toList());
        widget.onHabitUpdated();
      }
    }
  }

  void _toggleDayCompletion(DateTime day) {
    final dayKey = DateTime(day.year, day.month, day.day);
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    
    // Prevent clicking on future dates
    if (dayKey.isAfter(todayKey)) {
      return;
    }
    
    final completionTime = TimeOfDay.now();
    
    setState(() {
      if (_habit.completedDates.any((d) => 
        d.year == dayKey.year && 
        d.month == dayKey.month && 
        d.day == dayKey.day
      )) {
        _habit.completedDates.removeWhere((d) => 
          d.year == dayKey.year && 
          d.month == dayKey.month && 
          d.day == dayKey.day
        );
        _habit.completionTimes.removeWhere((ct) => 
          ct.date.year == dayKey.year && 
          ct.date.month == dayKey.month && 
          ct.date.day == dayKey.day
        );
      } else {
        _habit.completedDates.add(dayKey);
        _habit.completionTimes.add(CompletionTime(
          date: dayKey,
          time: completionTime,
        ));
      }
    });
    
    _updateHabit();
  }

  Widget _buildContributionCalendar() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Create a 4x7 grid (4 weeks, 7 days each)
    List<Widget> gridWidgets = [];
    
    // Find the most recent Sunday (or today if it's Sunday)
    DateTime startDate;
    if (today.weekday == DateTime.sunday) {
      startDate = today.subtract(const Duration(days: 27)); // 4 weeks back
    } else {
      // Go back to the most recent Sunday, then subtract 3 more weeks
      startDate = today.subtract(Duration(days: today.weekday))
          .subtract(const Duration(days: 21)); // 3 weeks back
    }
    
    // Add weekday headers
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    for (final weekday in weekdays) {
      gridWidgets.add(
        Container(
          width: 30,
          height: 30,
          margin: const EdgeInsets.all(2),
          child: Center(
            child: Text(
              weekday,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
              ),
            ),
          ),
        ),
      );
    }
    
    // Build the grid (4 rows, 7 columns)
    for (int week = 0; week < 4; week++) {
      for (int day = 0; day < 7; day++) {
        final currentDate = startDate.add(Duration(days: week * 7 + day));
        final isToday = currentDate.year == today.year && 
                       currentDate.month == today.month && 
                       currentDate.day == today.day;
        final isFuture = currentDate.isAfter(today);
        final isCompleted = _habit.completedDates.any((d) => 
          d.year == currentDate.year && 
          d.month == currentDate.month && 
          d.day == currentDate.day
        );
        
        gridWidgets.add(
          GestureDetector(
            onTap: isFuture ? null : () => _toggleDayCompletion(currentDate),
            child: Tooltip(
              message: DateFormat('MMM dd, yyyy').format(currentDate),
              child: Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: isCompleted 
                    ? _habit.color 
                    : (isFuture ? Colors.grey[100] : Colors.grey[200]),
                  borderRadius: BorderRadius.circular(6),
                  border: isToday 
                    ? Border.all(color: _habit.color, width: 2)
                    : null,
                ),
                child: Center(
                  child: Text(
                    '${currentDate.day}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isCompleted ? Colors.white : Colors.grey[600],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Activity Grid (Last 28 Days)',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: gridWidgets,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                width: 12,
                height: 12,
                color: Colors.grey[200],
                margin: const EdgeInsets.only(right: 4),
              ),
              Text(
                'No activity',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 12,
                height: 12,
                color: _habit.color,
                margin: const EdgeInsets.only(right: 4),
              ),
              Text(
                'Completed',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStats() {
    final streak = _calculateCurrentStreak();
    final longestStreak = _calculateLongestStreak();
    final totalCompleted = _habit.completedDates.length;
    final bestTime = _calculateBestTime();
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('Current Streak', '$streak days', Icons.local_fire_department, Colors.orange),
          _buildStatItem('Longest Streak', '$longestStreak days', Icons.timeline, Colors.blue),
          _buildStatItem('Completed', '$totalCompleted days', Icons.check_circle, Colors.green),
          _buildStatItem('Best Time', bestTime, Icons.access_time, Colors.purple),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Icon(icon, color: color, size: 30),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }




  String _calculateBestTime() {
    if (_habit.completionTimes.isEmpty) return '--:--';
    
    final completionHours = _habit.completionTimes.map((ct) => ct.time.hour).toList();
    final hourCounts = <int, int>{};
    
    for (final hour in completionHours) {
      hourCounts[hour] = (hourCounts[hour] ?? 0) + 1;
    }
    
    if (hourCounts.isEmpty) return '--:--';
    
    final mostCommonHour = hourCounts.entries
        .reduce((a, b) => a.value > b.value ? a : b)
        .key;
    
    final mostCommonTime = TimeOfDay(hour: mostCommonHour, minute: 0);
    return _formatTime(mostCommonTime);
  }

  int _calculateCurrentStreak() {
    int streak = 0;
    DateTime current = DateTime.now();
    
    while (streak < 365) {
      final dayKey = DateTime(current.year, current.month, current.day);
      
      if (_habit.completedDates.any((d) => 
        d.year == dayKey.year && 
        d.month == dayKey.month && 
        d.day == dayKey.day
      )) {
        streak++;
      } else {
        break;
      }
      
      current = current.subtract(const Duration(days: 1));
    }
    
    return streak;
  }

  int _calculateLongestStreak() {
    int longestStreak = 0;
    int currentStreak = 0;
    
    final sortedDates = _habit.completedDates.toList()..sort((a, b) => a.compareTo(b));
    
    if (sortedDates.isEmpty) return 0;
    
    DateTime prevDate = sortedDates.first;
    
    for (final date in sortedDates) {
      final diff = date.difference(prevDate).inDays;
      
      if (diff == 1) {
        currentStreak++;
      } else {
        currentStreak = 1;
      }
      
      if (currentStreak > longestStreak) {
        longestStreak = currentStreak;
      }
      
      prevDate = date;
    }
    
    return longestStreak;
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  void _showDeleteDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Habit'),
        content: const Text('Are you sure you want to delete this habit? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              widget.onHabitDeleted(_habit.id);
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            floating: false,
            pinned: true,
            backgroundColor: _habit.color,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                _habit.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 24,
                ),
              ),
              centerTitle: false,
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _habit.color,
                      _habit.color.withOpacity(0.8),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_habit.description.isNotEmpty)
                        Text(
                          _habit.description,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          for (int day in _habit.repeatDays)
                            Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _getDayName(day),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                onSelected: (value) {
                  if (value == 'edit') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AddEditHabitPage(
                          onSave: (name, description, color, repeatDays, bestTimes) {
                            final updatedHabit = Habit(
                              id: _habit.id,
                              name: name,
                              description: description,
                              color: color,
                              repeatDays: repeatDays,
                              bestTimes: bestTimes,
                              completedDates: _habit.completedDates,
                              completionTimes: _habit.completionTimes,
                            );
                            setState(() => _habit = updatedHabit);
                            _updateHabit();
                          },
                          habitToEdit: _habit,
                        ),
                      ),
                    ).then((_) => widget.onHabitUpdated());
                  } else if (value == 'delete') {
                    _showDeleteDialog();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit, color: Colors.blue),
                        SizedBox(width: 8),
                        Text('Edit Habit'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Delete Habit'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Quick action for today
                  GestureDetector(
                    onTap: () {
                      final today = DateTime.now();
                      final todayKey = DateTime(today.year, today.month, today.day);
                      _toggleDayCompletion(todayKey);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isTodayCompleted() ? Icons.check_circle : Icons.add_circle,
                            color: _isTodayCompleted() ? Colors.green : _habit.color,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _isTodayCompleted() ? 'Completed Today' : 'Mark Today Complete',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: _isTodayCompleted() ? Colors.green : _habit.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  
                  _buildStats(),
                                    
                  const SizedBox(height: 20),
                  
                  _buildContributionCalendar(),
                  
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isTodayCompleted() {
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    return _habit.completedDates.any((d) => 
      d.year == todayKey.year && 
      d.month == todayKey.month && 
      d.day == todayKey.day
    );
  }

  String _getDayName(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[weekday - 1];
  }
}

class AddEditHabitPage extends StatefulWidget {
  final Function(String, String, Color, List<int>, List<TimeOfDay>) onSave;
  final Habit? habitToEdit;

  const AddEditHabitPage({
    super.key,
    required this.onSave,
    this.habitToEdit,
  });

  @override
  _AddEditHabitPageState createState() => _AddEditHabitPageState();
}

class _AddEditHabitPageState extends State<AddEditHabitPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  Color _selectedColor = Colors.blue;
  final List<int> _selectedDays = [1, 2, 3, 4, 5]; // Default: Mon-Fri
  final List<TimeOfDay> _bestTimes = [];

  @override
  void initState() {
    super.initState();
    if (widget.habitToEdit != null) {
      _nameController.text = widget.habitToEdit!.name;
      _descriptionController.text = widget.habitToEdit!.description;
      _selectedColor = widget.habitToEdit!.color;
      _selectedDays.clear();
      _selectedDays.addAll(widget.habitToEdit!.repeatDays);
      _bestTimes.clear();
      _bestTimes.addAll(widget.habitToEdit!.bestTimes);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _addBestTime() async {
    if (_bestTimes.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maximum 5 best times allowed'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: ColorScheme.light(
              primary: _selectedColor,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedTime != null) {
      setState(() {
        _bestTimes.add(pickedTime);
        _bestTimes.sort((a, b) => a.hour.compareTo(b.hour));
      });
    }
  }

  void _removeBestTime(TimeOfDay time) {
    setState(() {
      _bestTimes.remove(time);
    });
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.habitToEdit == null ? 'Add Habit' : 'Edit Habit'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _saveHabit,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Name field
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Habit Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
                prefixIcon: Icon(Icons.psychology),
                counterText: '',
              ),
              maxLength: 50,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter a habit name';
                }
                if (value.length > 50) {
                  return 'Habit name must be 50 characters or less';
                }
                return null;
              },
            ),

            const SizedBox(height: 16),

            // Description field
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description (Optional)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
                prefixIcon: Icon(Icons.description),
                counterText: '',
              ),
              maxLength: 100,
              maxLines: 3,
              validator: (value) {
                if (value != null && value.length > 100) {
                  return 'Description must be 100 characters or less';
                }
                return null;
              },
            ),

            const SizedBox(height: 24),

            // Color selection
            _buildColorSelection(),

            const SizedBox(height: 24),

            // Repeat days
            _buildRepeatDaysSelection(),

            const SizedBox(height: 24),

            // Best times
            _buildBestTimesSelection(),

            const SizedBox(height: 32),

            // Save button
            ElevatedButton(
              onPressed: _saveHabit,
              style: ElevatedButton.styleFrom(
                backgroundColor: _selectedColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                widget.habitToEdit == null ? 'Add Habit' : 'Update Habit',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorSelection() {
    final List<Color> colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.red,
      Colors.purple,
      Colors.pink,
      Colors.teal,
      Colors.cyan,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Color',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          children: colors.map((color) {
            return GestureDetector(
              onTap: () => setState(() => _selectedColor = color),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(20),
                  border: _selectedColor.value == color.value
                      ? Border.all(color: Colors.black, width: 3)
                      : null,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildRepeatDaysSelection() {
    const List<String> days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Repeat Days',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: List.generate(7, (index) {
            final dayNumber = index + 1;
            final isSelected = _selectedDays.contains(dayNumber);
            return FilterChip(
              selected: isSelected,
              label: Text(days[index]),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedDays.add(dayNumber);
                  } else {
                    _selectedDays.remove(dayNumber);
                  }
                  _selectedDays.sort();
                });
              },
              selectedColor: _selectedColor.withOpacity(0.2),
              checkmarkColor: _selectedColor,
              labelStyle: TextStyle(
                color: isSelected ? _selectedColor : Colors.grey[700],
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildBestTimesSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Best Times to Complete',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
            Text(
              '(${_bestTimes.length}/5)',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Add up to 5 times when you prefer to complete this habit',
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 12),
        
        // Add time button
        OutlinedButton.icon(
          onPressed: _addBestTime,
          icon: const Icon(Icons.add),
          label: const Text('Add Best Time'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _selectedColor,
            side: BorderSide(color: _selectedColor),
          ),
        ),
        
        const SizedBox(height: 12),
        
        // List of best times
        if (_bestTimes.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _bestTimes.map((time) {
              return Chip(
                label: Text(
                  _formatTime(time),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                backgroundColor: _selectedColor.withOpacity(0.1),
                deleteIcon: const Icon(Icons.close, size: 16),
                onDeleted: () => _removeBestTime(time),
                labelStyle: TextStyle(
                  color: _selectedColor,
                  fontWeight: FontWeight.w600,
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  void _saveHabit() {
    if (_formKey.currentState!.validate()) {
      widget.onSave(
        _nameController.text,
        _descriptionController.text,
        _selectedColor,
        _selectedDays,
        _bestTimes,
      );
      Navigator.pop(context);
    }
  }
}

class CompletionTime {
  final DateTime date;
  final TimeOfDay time;

  CompletionTime({
    required this.date,
    required this.time,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': date.toIso8601String(),
      'time': '${time.hour}:${time.minute}',
    };
  }

  factory CompletionTime.fromMap(Map<String, dynamic> map) {
    try {
      final date = DateTime.tryParse(map['date'] ?? '') ?? DateTime.now();
      final timeParts = (map['time'] ?? '0:0').split(':');
      final hour = int.tryParse(timeParts[0]) ?? 0;
      final minute = int.tryParse(timeParts.length > 1 ? timeParts[1] : '0') ?? 0;
      
      return CompletionTime(
        date: date,
        time: TimeOfDay(hour: hour, minute: minute),
      );
    } catch (_) {
      return CompletionTime(
        date: DateTime.now(),
        time: TimeOfDay.now(),
      );
    }
  }
}

class Habit {
  String id;
  String name;
  String description;
  Color color;
  List<int> repeatDays;
  List<DateTime> completedDates;
  List<CompletionTime> completionTimes;
  List<TimeOfDay> bestTimes;

  Habit({
    String? id,
    required this.name,
    required this.description,
    required this.color,
    required this.repeatDays,
    List<DateTime>? completedDates,
    List<CompletionTime>? completionTimes,
    List<TimeOfDay>? bestTimes,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
       completedDates = completedDates ?? [],
       completionTimes = completionTimes ?? [],
       bestTimes = bestTimes ?? [];

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'color': color.value,
      'repeatDays': repeatDays,
      'completedDates': completedDates.map((date) => date.toIso8601String()).toList(),
      'completionTimes': completionTimes.map((ct) => ct.toMap()).toList(),
      'bestTimes': bestTimes.map((time) => '${time.hour}:${time.minute}').toList(),
    };
  }

  factory Habit.fromMap(Map<String, dynamic> map) {
    try {
      final id = map['id']?.toString();
      final name = map['name']?.toString() ?? '';
      final description = map['description']?.toString() ?? '';

      int colorValue = 0xFF667eea;
      final rawColor = map['color'];
      if (rawColor is int) {
        colorValue = rawColor;
      } else if (rawColor is String) {
        colorValue = int.tryParse(rawColor) ?? colorValue;
      }

      List<int> repeat = [];
      final rawRepeat = map['repeatDays'];
      if (rawRepeat is List) {
        repeat = rawRepeat.map<int>((r) {
          if (r is int) return r;
          if (r is String) return int.tryParse(r) ?? 1;
          return 1;
        }).toList();
      }

      List<DateTime> completed = [];
      final rawCompleted = map['completedDates'];
      if (rawCompleted is List) {
        completed = rawCompleted.map<DateTime>((d) {
          if (d is DateTime) return d;
          if (d is String) return DateTime.tryParse(d) ?? DateTime.now();
          return DateTime.now();
        }).toList();
      }

      List<CompletionTime> completionTimes = [];
      final rawCompletionTimes = map['completionTimes'];
      if (rawCompletionTimes is List) {
        completionTimes = rawCompletionTimes.map<CompletionTime>((ct) {
          if (ct is Map) {
            return CompletionTime.fromMap(Map<String, dynamic>.from(ct));
          }
          return CompletionTime(date: DateTime.now(), time: TimeOfDay.now());
        }).toList();
      }

      List<TimeOfDay> bestTimes = [];
      final rawBestTimes = map['bestTimes'];
      if (rawBestTimes is List) {
        bestTimes = rawBestTimes.map<TimeOfDay>((bt) {
          if (bt is String) {
            final parts = bt.split(':');
            if (parts.length >= 2) {
              final hour = int.tryParse(parts[0]) ?? 0;
              final minute = int.tryParse(parts[1]) ?? 0;
              return TimeOfDay(hour: hour, minute: minute);
            }
          }
          return const TimeOfDay(hour: 9, minute: 0);
        }).toList();
      }

      return Habit(
        id: id,
        name: name,
        description: description,
        color: Color(colorValue),
        repeatDays: repeat,
        completedDates: completed,
        completionTimes: completionTimes,
        bestTimes: bestTimes,
      );
    } catch (_) {
      return Habit(
        name: map['name']?.toString() ?? '',
        description: map['description']?.toString() ?? '',
        color: const Color(0xFF667eea),
        repeatDays: (map['repeatDays'] is List) ? List<int>.from(map['repeatDays']) : [1,2,3,4,5],
      );
    }
  }
}