import 'package:flutter/material.dart';

class SimpleSearchableDropdown extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final String? value;
  final Function(String?) onChanged;
  final String labelText;
  final String hintText;
  final String? errorText;
  final Widget? prefixIcon;
  final String displayKey; // Key to display text (e.g., 'username')
  final String valueKey;  // Key for value (e.g., 'id')

  const SimpleSearchableDropdown({
    Key? key,
    required this.items,
    required this.onChanged,
    required this.labelText,
    required this.hintText,
    required this.displayKey,
    required this.valueKey,
    this.value,
    this.errorText,
    this.prefixIcon, required Color primaryColor, Color? backgroundColor, required Color textColor, required Color borderColor,
  }) : super(key: key);

  @override
  State<SimpleSearchableDropdown> createState() => _SimpleSearchableDropdownState();
}

class _SimpleSearchableDropdownState extends State<SimpleSearchableDropdown> {
  List<Map<String, dynamic>> _filteredItems = [];
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredItems = List.from(widget.items);
  }

  @override
  void didUpdateWidget(SimpleSearchableDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items != widget.items) {
      _filteredItems = List.from(widget.items);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterItems(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _filteredItems = List.from(widget.items);
      } else {
        _filteredItems = widget.items.where((item) {
          final String display = item[widget.displayKey]?.toString().toLowerCase() ?? '';
          return display.contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  String _getSelectedItemText() {
    if (widget.value == null) return '';
    
    for (var item in widget.items) {
      if (item[widget.valueKey] == widget.value) {
        return item[widget.displayKey] ?? '';
      }
    }
    
    return '';
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: 'بحث...',
        prefixIcon: Icon(Icons.search),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onChanged: _filterItems,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FormField<String>(
          initialValue: widget.value,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return widget.errorText;
            }
            return null;
          },
          builder: (FormFieldState<String> state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Label
                Text(
                  widget.labelText,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 8),
                
                // Search Field
                _buildSearchField(),
                SizedBox(height: 8),
                
                // Selected Value Display
                if (widget.value != null && _getSelectedItemText().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      children: [
                        Text('المحدد: ', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(_getSelectedItemText()),
                      ],
                    ),
                  ),
                
                // Dropdown List with Border
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  constraints: BoxConstraints(
                    maxHeight: 200,
                  ),
                  child: _filteredItems.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Center(
                            child: Text(
                              'لا توجد نتائج',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _filteredItems.length,
                          separatorBuilder: (context, index) => Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = _filteredItems[index];
                            final isSelected = item[widget.valueKey] == widget.value;
                            
                            return ListTile(
                              dense: true,
                              tileColor: isSelected ? Colors.grey.shade200 : null,
                              title: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: Colors.green.withOpacity(0.2),
                                    radius: 16,
                                    child: Text(
                                      (item[widget.displayKey] as String? ?? 'م').substring(0, 1),
                                      style: TextStyle(
                                        color: Colors.green,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Text(item[widget.displayKey] ?? ''),
                                ],
                              ),
                              onTap: () {
                                widget.onChanged(item[widget.valueKey]);
                                _searchController.clear();
                                _filterItems('');
                                state.didChange(item[widget.valueKey]);
                              },
                            );
                          },
                        ),
                ),
                
                // Error Text
                if (state.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0, left: 12.0),
                    child: Text(
                      state.errorText!,
                      style: TextStyle(
                        color: Colors.red[700],
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}