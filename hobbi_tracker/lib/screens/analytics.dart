// analytics_screen.dart

import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';

import 'habit_screen.dart';

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  _AnalyticsPageState createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  final List<Habit> _habits = [];
  bool _isLoading = true;
  DateTimeRange _selectedDateRange = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 60)),
    end: DateTime.now(),
  );
  String _selectedTimeFrame = '60_days';
  
  // For contribution grid navigation
  DateTime _contributionStartDate = DateTime.now().subtract(const Duration(days: 60));
  int _contributionDays = 60;

  @override
  void initState() {
    super.initState();
    _loadHabits();
  }

  Future<void> _loadHabits() async {
    try {
      if (!Hive.isBoxOpen('habits')) {
        await Hive.openBox('habits');
      }
      final habitBox = Hive.box('habits');
      final raw = habitBox.get('habits', defaultValue: []);
      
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
    } catch (e) {
      debugPrint('Error loading habits: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _updateTimeFrame(String timeFrame) {
    setState(() {
      _selectedTimeFrame = timeFrame;
      final now = DateTime.now();
      
      switch (timeFrame) {
        case '7_days':
          _selectedDateRange = DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          );
          break;
        case '30_days':
          _selectedDateRange = DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          );
          break;
        case '60_days':
          _selectedDateRange = DateTimeRange(
            start: now.subtract(const Duration(days: 60)),
            end: now,
          );
          _contributionStartDate = now.subtract(const Duration(days: 60));
          break;
        case '90_days':
          _selectedDateRange = DateTimeRange(
            start: now.subtract(const Duration(days: 90)),
            end: now,
          );
          break;
        case 'year':
          _selectedDateRange = DateTimeRange(
            start: now.subtract(const Duration(days: 365)),
            end: now,
          );
          break;
        case 'all_time':
          // Calculate earliest date from habits
          final earliestDate = _calculateEarliestDate();
          _selectedDateRange = DateTimeRange(
            start: earliestDate,
            end: now,
          );
          break;
      }
    });
  }

  DateTime _calculateEarliestDate() {
    DateTime earliest = DateTime.now();
    
    for (final habit in _habits) {
      for (final date in habit.completedDates) {
        if (date.isBefore(earliest)) {
          earliest = date;
        }
      }
    }
    
    return earliest.subtract(const Duration(days: 7)); // Add buffer
  }

  Map<String, dynamic> _calculateAnalytics() {
    if (_habits.isEmpty) {
      return {
        'totalCompleted': 0,
        'totalStreak': 0,
        'successRate': 0.0,
        'bestDay': 'None',
        'bestTime': 'None',
        'mostConsistentHabit': 'None',
        'totalPossible': 0,
      };
    }

    // Calculate total completions in date range
    int totalCompleted = 0;
    int totalPossible = 0;
    Map<int, int> completionsByWeekday = {};
    Map<int, int> completionsByHour = {};
    Map<String, int> habitCompletionCount = {};


    for (final habit in _habits) {
      // Count completions for this habit
      int habitCompletions = 0;
      
      for (final date in habit.completedDates) {
        if (date.isAfter(_selectedDateRange.start.subtract(const Duration(days: 1))) &&
            date.isBefore(_selectedDateRange.end.add(const Duration(days: 1)))) {
          habitCompletions++;
          totalCompleted++;
          
          // Track by weekday
          final weekday = date.weekday;
          completionsByWeekday[weekday] = (completionsByWeekday[weekday] ?? 0) + 1;
        }
      }
      
      habitCompletionCount[habit.name] = habitCompletions;
      
      // Calculate possible completions based on repeat days
      DateTime current = _selectedDateRange.start;
      while (current.isBefore(_selectedDateRange.end.add(const Duration(days: 1)))) {
        if (habit.repeatDays.contains(current.weekday)) {
          totalPossible++;
        }
        current = current.add(const Duration(days: 1));
      }
    }

    // Calculate completion times by hour
    for (final habit in _habits) {
      for (final completion in habit.completionTimes) {
        if (completion.date.isAfter(_selectedDateRange.start.subtract(const Duration(days: 1))) &&
            completion.date.isBefore(_selectedDateRange.end.add(const Duration(days: 1)))) {
          final hour = completion.time.hour;
          completionsByHour[hour] = (completionsByHour[hour] ?? 0) + 1;
        }
      }
    }

    // Find best day
    String bestDay = 'None';
    if (completionsByWeekday.isNotEmpty) {
      final bestWeekday = completionsByWeekday.entries
          .reduce((a, b) => a.value > b.value ? a : b)
          .key;
      bestDay = _getDayName(bestWeekday);
    }

    // Find best time
    String bestTime = 'None';
    if (completionsByHour.isNotEmpty) {
      final bestHour = completionsByHour.entries
          .reduce((a, b) => a.value > b.value ? a : b)
          .key;
      bestTime = '${bestHour}:00';
    }

    // Find most consistent habit
    String mostConsistentHabit = 'None';
    if (habitCompletionCount.isNotEmpty) {
      mostConsistentHabit = habitCompletionCount.entries
          .reduce((a, b) => a.value > b.value ? a : b)
          .key;
    }

    // Calculate success rate
    double successRate = totalPossible > 0 ? (totalCompleted / totalPossible) * 100 : 0.0;

    // Calculate total streak (sum of current streaks for all habits)
    int totalStreak = 0;
    for (final habit in _habits) {
      totalStreak += _calculateStreak(habit);
    }

    return {
      'totalCompleted': totalCompleted,
      'totalStreak': totalStreak,
      'successRate': successRate,
      'bestDay': bestDay,
      'bestTime': bestTime,
      'mostConsistentHabit': mostConsistentHabit,
      'totalPossible': totalPossible,
      'completionsByWeekday': completionsByWeekday,
      'completionsByHour': completionsByHour,
      'habitCompletionCount': habitCompletionCount,
    };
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

  // Widget _buildContributionGrid() {
  //   final analytics = _calculateAnalytics();
  //   final daysInRange = _selectedDateRange.end.difference(_selectedDateRange.start).inDays + 1;
    
  //   if (daysInRange > 90) {
  //     return _buildYearContributionGrid();
  //   } else {
  //     return _buildGitHubContributionGrid();
  //   }
  // }

  Widget _buildGitHubContributionGrid() {
    // Calculate end date (yesterday, since today might not be complete)
    final endDate = _contributionStartDate.add(Duration(days: _contributionDays - 1));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Organize days into weeks
    final List<List<DateTime?>> weeks = [];
    List<DateTime?> currentWeek = [];
    
    // Fill grid with 60 days (8-9 weeks)
    for (int i = 0; i < _contributionDays; i++) {
      final currentDate = endDate.subtract(Duration(days: _contributionDays - 1 - i));
      currentWeek.add(currentDate);
      
      // Start new week on Sunday
      if (currentDate.weekday == 7 || i == _contributionDays - 1) {
        weeks.add(List.from(currentWeek));
        currentWeek.clear();
      }
    }
    
    // Calculate max completions for intensity scaling
    int maxCompletions = 0;
    final Map<String, int> dailyCompletions = {};
    
    for (final week in weeks) {
      for (final day in week) {
        if (day != null) {
          int dayCompletions = 0;
          for (final habit in _habits) {
            if (habit.completedDates.any((d) => 
              d.year == day.year && 
              d.month == day.month && 
              d.day == day.day
            )) {
              dayCompletions++;
            }
          }
          dailyCompletions['${day.year}-${day.month}-${day.day}'] = dayCompletions;
          if (dayCompletions > maxCompletions) {
            maxCompletions = dayCompletions;
          }
        }
      }
    }
    
    // If no completions, set max to 1 to avoid division by zero
    if (maxCompletions == 0) maxCompletions = 1;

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
          // Header with navigation
          Row(
            children: [
              Text(
                'Habit Contributions',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey[800],
                ),
              ),
              const Spacer(),

            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
                            IconButton(
                icon: Icon(Icons.chevron_left, color: Colors.grey[700]),
                onPressed: () {
                  setState(() {
                    _contributionStartDate = _contributionStartDate.subtract( Duration(days: _contributionDays));
                  });
                },
                tooltip: 'Previous ${
                  _contributionDays == 60 ? '60 days' : 
                  _contributionDays == 30 ? '30 days' : 
                  '$_contributionDays days'
                }',
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  DateFormat('MMM d').format(_contributionStartDate) +
                  ' - ' +
                  DateFormat('MMM d, yyyy').format(endDate),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.chevron_right,
                  color: endDate.isBefore(today.subtract(const Duration(days: 1))) 
                      ? Colors.grey[700] 
                      : Colors.grey[300],
                ),
                onPressed: endDate.isBefore(today.subtract(const Duration(days: 1))) 
                    ? () {
                        setState(() {
                          _contributionStartDate = _contributionStartDate.add( Duration(days: _contributionDays));
                          // Don't go beyond today
                          if (_contributionStartDate.add(Duration(days: _contributionDays - 1)).isAfter(today)) {
                            _contributionStartDate = today.subtract(Duration(days: _contributionDays - 1));
                          }
                        });
                      }
                    : null,
                tooltip: endDate.isBefore(today.subtract(const Duration(days: 1))) 
                    ? 'Next ${
                        _contributionDays == 60 ? '60 days' : 
                        _contributionDays == 30 ? '30 days' : 
                        '${_contributionDays} days'
                      }'
                    : 'Already at current period',
              ),
            ],
          ),
          Text(
            'Click on a day to see details',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          
          // Contribution grid
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Day labels column
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const SizedBox(height: 12),
                    ...['Mon', '', 'Wed', '', 'Fri', '', 'Sun'].map((day) {
                      return Container(
                        height: 20,
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          day,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                const SizedBox(width: 8),
                
                // Weeks grid
                ...weeks.asMap().entries.map((weekEntry) {
                  final weekIndex = weekEntry.key;
                  final week = weekEntry.value;
                  
                  return Column(
                    children: [
                      // Month label (only show for first week of month)
                      Text(
                        weekIndex == 0 || 
                        (week[0] != null && 
                         week[0]!.day <= 7 && 
                         (weeks[weekIndex - 1][0] == null || 
                          weeks[weekIndex - 1][0]!.day > 7))
                            ? DateFormat('MMM').format(week[0]!)
                            : '',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 4),
                      
                      // Week column
                      ...week.asMap().entries.map((dayEntry) {
                        final day = dayEntry.value;
                        
                        if (day == null) {
                          return Container(
                            width: 20,
                            height: 20,
                            margin: const EdgeInsets.only(bottom: 4),
                          );
                        }
                        
                        final completions = dailyCompletions['${day.year}-${day.month}-${day.day}'] ?? 0;
                        final intensity = completions / maxCompletions;
                        
                        return GestureDetector(
                          onTap: () {
                            _showDayDetails(day, completions);
                          },
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: Tooltip(
                              message: '${DateFormat('MMM d, yyyy').format(day)}\n$completions habit${completions != 1 ? 's' : ''} completed',
                              textStyle: const TextStyle(fontSize: 13),
                              child: _buildGitHubContributionCell(intensity, isToday: day.year == today.year && day.month == today.month && day.day == today.day),
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                }),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Less',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(width: 12),
              _buildGitHubContributionCell(0.0),
              const SizedBox(width: 4),
              _buildGitHubContributionCell(0.25),
              const SizedBox(width: 4),
              _buildGitHubContributionCell(0.5),
              const SizedBox(width: 4),
              _buildGitHubContributionCell(0.75),
              const SizedBox(width: 4),
              _buildGitHubContributionCell(1.0),
              const SizedBox(width: 12),
              Text(
                'More',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 8),
          Center(
            child: Text(
              '${maxCompletions} completions max in a day',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[500],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDayDetails(DateTime day, int completions) {
    showDialog(
      context: context,
      builder: (context) {
        // Find which habits were completed on this day
        final completedHabits = _habits.where((habit) {
          return habit.completedDates.any((d) => 
            d.year == day.year && 
            d.month == day.month && 
            d.day == day.day
          );
        }).toList();
        
        return AlertDialog(
          title: Text(
            DateFormat('EEEE, MMMM d, yyyy').format(day),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$completions habit${completions != 1 ? 's' : ''} completed',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey[700],
                  ),
                ),
                const SizedBox(height: 16),
                
                if (completedHabits.isEmpty)
                  Text(
                    'No habits completed on this day',
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontStyle: FontStyle.italic,
                    ),
                  )
                else
                  ...completedHabits.map((habit) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: habit.color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: habit.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            habit.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[800],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGitHubContributionCell(double intensity, {bool isToday = false}) {
    Color color;
    
    if (intensity == 0) {
      color = Colors.grey[200]!;
    } else if (intensity < 0.25) {
      color = const Color.fromARGB(255, 188, 231, 195);
    } else if (intensity < 0.5) {
      color = const Color.fromARGB(255, 110, 196, 132);
    } else if (intensity < 0.75) {
      color = const Color.fromARGB(255, 62, 184, 95);
    } else {
      color = const Color(0xFF216E39);
    }
    
    return Container(
      width: 20,
      height: 20,
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
        border: isToday 
            ? Border.all(color: Colors.black.withOpacity(0.3), width: 1.5)
            : null,
        boxShadow: isToday
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
    );
  }

  // Widget _buildYearContributionGrid() {
  //   final startDate = _selectedDateRange.start;
  //   final endDate = _selectedDateRange.end;
    
  //   // Group by month
  //   final Map<String, int> monthlyContributions = {};
  //   DateTime current = startDate;
    
  //   while (current.isBefore(endDate.add(const Duration(days: 1)))) {
  //     final monthKey = DateFormat('MMM').format(current);
  //     monthlyContributions[monthKey] = 0;
      
  //     final nextMonth = DateTime(current.year, current.month + 1, 1);
  //     if (nextMonth.isAfter(endDate)) break;
  //     current = nextMonth;
  //   }
    
  //   // Calculate contributions per month
  //   for (final habit in _habits) {
  //     for (final date in habit.completedDates) {
  //       if (date.isAfter(startDate.subtract(const Duration(days: 1))) &&
  //           date.isBefore(endDate.add(const Duration(days: 1)))) {
  //         final monthKey = DateFormat('MMM').format(date);
  //         if (monthlyContributions.containsKey(monthKey)) {
  //           monthlyContributions[monthKey] = monthlyContributions[monthKey]! + 1;
  //         }
  //       }
  //     }
  //   }
    
  //   final maxContributions = monthlyContributions.values.isNotEmpty 
  //       ? monthlyContributions.values.reduce((a, b) => a > b ? a : b) 
  //       : 1;
    
  //   return Container(
  //     padding: const EdgeInsets.all(20),
  //     decoration: BoxDecoration(
  //       color: Colors.white,
  //       borderRadius: BorderRadius.circular(20),
  //       boxShadow: [
  //         BoxShadow(
  //           color: Colors.black.withOpacity(0.05),
  //           blurRadius: 10,
  //           offset: const Offset(0, 5),
  //         ),
  //       ],
  //     ),
  //     child: Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         Text(
  //           'Monthly Overview',
  //           style: TextStyle(
  //             fontSize: 18,
  //             fontWeight: FontWeight.w700,
  //             color: Colors.grey[800],
  //           ),
  //         ),
  //         const SizedBox(height: 8),
  //         Text(
  //           'Habit completions by month',
  //           style: TextStyle(
  //             color: Colors.grey[600],
  //             fontSize: 14,
  //           ),
  //         ),
  //         const SizedBox(height: 20),
          
  //         Wrap(
  //           spacing: 8,
  //           runSpacing: 12,
  //           children: monthlyContributions.entries.map((entry) {
  //             final intensity = maxContributions > 0 ? (entry.value / maxContributions) : 0;
              
  //             return Column(
  //               children: [
  //                 _buildGitHubContributionCell(intensity.toDouble(), ),
  //                 const SizedBox(height: 4),
  //                 Text(
  //                   entry.key,
  //                   style: TextStyle(
  //                     fontSize: 12,
  //                     color: Colors.grey[600],
  //                   ),
  //                 ),
  //                 const SizedBox(height: 2),
  //                 Text(
  //                   '${entry.value}',
  //                   style: TextStyle(
  //                     fontSize: 11,
  //                     fontWeight: FontWeight.w600,
  //                     color: Colors.grey[700],
  //                   ),
  //                 ),
  //               ],
  //             );
  //           }).toList(),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildStatsGrid() {
    final analytics = _calculateAnalytics();
    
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
        children: [
          Text(
            'Overall Statistics',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 16),
          
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.5,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              _buildStatCard(
                '${analytics['totalCompleted']}',
                'Completions',
                Icons.check_circle,
                Colors.green,
              ),
              _buildStatCard(
                '${analytics['totalStreak']}',
                'Total Streak',
                Icons.local_fire_department,
                Colors.orange,
              ),
              _buildStatCard(
                '${analytics['successRate'].toStringAsFixed(1)}%',
                'Success Rate',
                Icons.trending_up,
                Colors.blue,
              ),
              _buildStatCard(
                analytics['bestDay'] as String,
                'Best Day',
                Icons.calendar_today,
                Colors.purple,
              ),
              _buildStatCard(
                analytics['bestTime'] as String,
                'Best Time',
                Icons.access_time,
                Colors.teal,
              ),
              _buildStatCard(
                analytics['mostConsistentHabit'] as String,
                'Consistent',
                Icons.star,
                Colors.amber,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String value, String label, IconData icon, Color color, {String? subtitle}) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.grey[800],
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[500],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHabitsRanking() {
    final analytics = _calculateAnalytics();
    final habitCompletionCount = analytics['habitCompletionCount'] as Map<String, int>;
    
    final sortedHabits = habitCompletionCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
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
          Text(
            'Habits Ranking',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Most to least completed habits',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          
          if (sortedHabits.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'No habits completed yet',
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else
            ...sortedHabits.asMap().entries.map((entry) {
              final index = entry.key;
              final habitEntry = entry.value;
              final habit = _habits.firstWhereOrNull((h) => h.name == habitEntry.key);
              
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: habit?.color.withOpacity(0.1) ?? Colors.grey[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: habit?.color ?? Colors.grey[600],
                      ),
                    ),
                  ),
                ),
                title: Text(
                  habitEntry.key,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                  ),
                ),
                subtitle: Text(
                  '${habitEntry.value} completions',
                  style: TextStyle(
                    color: Colors.grey[600],
                  ),
                ),
                trailing: Chip(
                  label: Text(
                    '${habitEntry.value}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: habit?.color.withOpacity(0.1) ?? Colors.grey[100],
                  labelStyle: TextStyle(
                    color: habit?.color ?? Colors.grey[600],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildWeeklyAnalysis() {
    final analytics = _calculateAnalytics();
    final completionsByWeekday = analytics['completionsByWeekday'] as Map<int, int>;
    
    final weekdays = [1, 2, 3, 4, 5, 6, 7];
    final maxCompletions = completionsByWeekday.values.isNotEmpty 
        ? completionsByWeekday.values.reduce((a, b) => a > b ? a : b) 
        : 1;
    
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
          Text(
            'Weekly Pattern',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Habit completions by day of week',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: weekdays.map((weekday) {
              final completions = completionsByWeekday[weekday] ?? 0;
              final height = maxCompletions > 0 ? (completions / maxCompletions * 60) : 0;
              
              return Column(
                children: [
                  Container(
                    width: 32,
                    height: height.toDouble(),
                    decoration: BoxDecoration(
                      color: Colors.blue,
                      borderRadius: BorderRadius.circular(8),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.blue.shade400,
                          Colors.blue.shade600,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _getDayAbbreviation(weekday),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$completions',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeAnalysis() {
    final analytics = _calculateAnalytics();
    final completionsByHour = analytics['completionsByHour'] as Map<int, int>;
    
    final hours = List.generate(24, (index) => index);
    final maxCompletions = completionsByHour.values.isNotEmpty 
        ? completionsByHour.values.reduce((a, b) => a > b ? a : b) 
        : 1;
    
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
          Text(
            'Time Distribution',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'When you complete habits most often',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          
          Wrap(
            spacing: 4,
            runSpacing: 8,
            children: hours.map((hour) {
              final completions = completionsByHour[hour] ?? 0;
              final width = 20.0;
              final height = maxCompletions > 0 ? (completions / maxCompletions * 40) : 0;
              
              return Column(
                children: [
                  Container(
                    width: width,
                    height: height.toDouble(),
                    decoration: BoxDecoration(
                      color: Colors.purple,
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.purple.shade300,
                          Colors.purple.shade500,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$hour',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeFrameSelector() {
    final timeFrames = [
      {'value': '7_days', 'label': '7 Days'},
      {'value': '30_days', 'label': '30 Days'},
      {'value': '60_days', 'label': '60 Days'},
      {'value': '90_days', 'label': '90 Days'},
      {'value': 'year', 'label': '1 Year'},
      {'value': 'all_time', 'label': 'All Time'},
    ];
    
    return Container(
      padding: const EdgeInsets.all(16),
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
          Text(
            'Time Frame',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: timeFrames.map((tf) {
              final isSelected = _selectedTimeFrame == tf['value'];
              return FilterChip(
                selected: isSelected,
                label: Text(tf['label']!),
                onSelected: (_) => _updateTimeFrame(tf['value']!),
                selectedColor: Colors.blue.withOpacity(0.2),
                checkmarkColor: Colors.blue,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.blue : Colors.grey[700],
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _getDayName(int weekday) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[weekday - 1];
  }

  String _getDayAbbreviation(int weekday) {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return days[weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Analytics',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 24,
          ),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadHabits,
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
                        Icons.analytics_outlined,
                        size: 80,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No habits to analyze',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Create some habits first to see analytics',
                        style: TextStyle(
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadHabits,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildTimeFrameSelector(),
                      const SizedBox(height: 20),
                      _buildStatsGrid(),
                      const SizedBox(height: 20),
                      _buildGitHubContributionGrid(),
                      const SizedBox(height: 20),
                      _buildHabitsRanking(),
                      const SizedBox(height: 20),
                      _buildWeeklyAnalysis(),
                      const SizedBox(height: 20),
                      _buildTimeAnalysis(),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
    );
  }
}