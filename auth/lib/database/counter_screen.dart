import 'package:auth/database/counter_db.dart';
import 'package:auth/database/counter_model.dart';
import 'package:flutter/material.dart';

class CounterScreen extends StatefulWidget {
  @override
  _CounterScreenState createState() => _CounterScreenState();
}

class _CounterScreenState extends State<CounterScreen> {
  List<Counter> counters = [];

  @override
  void initState() {
    super.initState();
    _loadCounters();
  }

  Future<void> _loadCounters() async {
    final data = await CounterDB.getCounters();
    setState(() => counters = data);
  }

  void _updateValue(int id, String value) async {
    await CounterDB.updateCounterValue(id, value);
    _loadCounters();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Counters')),
      body: Column(
        children: [
          // Header row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.grey[200],
            child: Row(
              children: const [
                Expanded(
                  child: Text(
                    'Name',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                SizedBox(
                  width: 100,
                  child: Text(
                    'Value',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 0),
          // List of counters
          Expanded(
            child: ListView.builder(
              itemCount: counters.length,
              itemBuilder: (context, i) {
                final counter = counters[i];
                return ListTile(
                  title: Text(counter.name),
                  trailing: SizedBox(
                    width: 100,
                    child: TextFormField(
                      initialValue: counter.value,
                      decoration: const InputDecoration(
                        hintText: 'Enter value',
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      onFieldSubmitted: (val) => _updateValue(counter.id!, val),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
