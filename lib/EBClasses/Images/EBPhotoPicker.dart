import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../Database/EBDatabase.dart';

class EBPhotoPicker extends StatefulWidget {
  const EBPhotoPicker({super.key});

  @override
  _EBPhotoPickerState createState() => _EBPhotoPickerState();
}

class _EBPhotoPickerState extends State<EBPhotoPicker> {
  List<AssetEntity> photos = [];
  final Map<AssetEntity, int> _selectedPhotos = {}; // Photo selection with sequence order
  int _selectionCount = 0; // Counter for assigning sequence numbers
  final List<String> availableAlbumNames = [];
  final Map<String, AssetPathEntity> availableAlbums = {};
  bool isLoading = true;
  String errorText = "";

  Future<void> loadPhotos() async {
    final PermissionState permission = await PhotoManager.requestPermissionExtend();

    if (permission.hasAccess) {
      final List<AssetPathEntity> albums = await PhotoManager.getAssetPathList();

      for (final album in albums) {
        final int count = await album.assetCountAsync; // Use assetCountAsync
        if (count > 0) {
          availableAlbumNames.add(album.name);
          availableAlbums[album.name] = album;
        }
      }

      if(albums.isNotEmpty) {
        final AssetPathEntity album = albums.first;
        photos = await album.getAssetListPaged(page: 0, size: 1000);
      } else {
        errorText = 'No photos found';
      }
    } else {
      print("Permission denied");
      errorText = 'Permission denied';

    }

    setState(() {
      isLoading = false;
    });
  }

  void _onPhotoTapped(AssetEntity photo) {
    setState(() {
      //debugPrint("=== setState ${DateTime.now()}");
      if (_selectedPhotos.containsKey(photo)) {
        // Remove photo and update sequence numbers
        _selectedPhotos.remove(photo);
        _updateSequenceNumbers();
      } else {
        // Add photo with a new sequence number
        _selectedPhotos[photo] = ++_selectionCount;
      }
    });
    //debugPrint("=== setState ${DateTime.now()}");
  }

  void _updateSequenceNumbers() {
    int order = 1;
    _selectedPhotos.forEach((key, _) {
      _selectedPhotos[key] = order++;
    });
    _selectionCount = _selectedPhotos.length;
  }

  @override
  void initState() {
    super.initState();
    loadPhotos();
  }

  @override
  Widget build(BuildContext context) {
    //final Orientation orientation = MediaQuery.of(context).orientation;
    int nColumns = 5;
    final String nColumnsFromSettings = EBDatabase.evaluate("settings.preferences.ThumbnailsPerRow")!;
    if (nColumnsFromSettings.isNotEmpty) {
      if (!nColumnsFromSettings.startsWith("set")) {
        nColumns = int.parse(nColumnsFromSettings);
      }
    }
    //if (orientation == Orientation.landscape) nColumns = 8;

    final String newValue = "";
    String defaultName = "";
    if (availableAlbumNames.isNotEmpty) defaultName = availableAlbumNames[0];
    return Column(
      children: [
        // AppBar-like row with title and Save button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
            DropdownButton<String>(
              value: defaultName, // Current selected value
              hint: const Text("Select an album"), // Placeholder text
              items: availableAlbumNames.map((value) {
                return DropdownMenuItem<String>(
                  value: value, // The actual value for this item
                  child: Text(value), // Display text for this item
                );
              }).toList(), // Convert List<String> to List<DropdownMenuItem<String>>
              onChanged: (newAlbum) async {
                if (newAlbum != null) {
                  // Load photos for the selected album
                  photos = await availableAlbums[newAlbum]!.getAssetListPaged(page: 0, size: 1000);
                  setState(() {});
                }
              },
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context, _selectedPhotos.keys.toList()); // Return selected photos
              },
              child: const Text(
                'Save',
                style: TextStyle(color: Colors.blue, fontSize: 16),
              ),
            ),
          ],
        ),
        Expanded(
          child: isLoading ? const Center(child: CircularProgressIndicator())
              : photos.isEmpty ? Center(child: Text(errorText))
              : GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: nColumns,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, index) {
                    final photo = photos[index];
                    return FutureBuilder<Uint8List?>(
                      future: photo.thumbnailDataWithSize(const ThumbnailSize(150, 150)),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.done && snapshot.data != null) {
                          final isSelected = _selectedPhotos.containsKey(photo);
                          final selectionOrder = _selectedPhotos[photo];
                          return GestureDetector(
                            onTap: () => _onPhotoTapped(photo),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Image.memory(
                                    snapshot.data!,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                if (isSelected)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: CircleAvatar(
                                      radius: 12,
                                      backgroundColor: Colors.blue,
                                      child: Text(
                                        '$selectionOrder',
                                        style: const TextStyle(color: Colors.white, fontSize: 12),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        } else {
                          return const Center(child: CircularProgressIndicator());
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

// Function to show the photo picker as a modal popup
Future<List<AssetEntity>?> showEBPhotoPicker(BuildContext context) async {
  return await showModalBottomSheet<List<AssetEntity>>(
    context: context,
    isScrollControlled: true, // Allow full-screen modal
    builder: (context) {
      return Container(
        height: MediaQuery.of(context).size.height * 0.9, // Use 90% of the screen height
        padding: const EdgeInsets.all(8.0),
        child: const EBPhotoPicker(),
      );
    },
  );
}

class PhotoPickerDemo extends StatelessWidget {
  const PhotoPickerDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Photo Picker")),
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final selectedPhotos = await showEBPhotoPicker(context);
            if (selectedPhotos != null) {
              print("Selected Photos: ${selectedPhotos.length}");
            }
          },
          child: const Text('Pick Photos'),
        ),
      ),
    );
  }
}
