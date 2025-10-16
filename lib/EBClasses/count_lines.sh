#!/bin/bash

# Find all Dart files in the current directory and its subdirectories
# and count the number of lines in each file.
# Then calculate the total number of lines.

echo "Counting lines in Dart files..."
total_lines=0

# Loop through all Dart files and count lines
while IFS= read -r file; do
  file_lines=$(wc -l < "$file")
  echo "$file: $file_lines lines"
  total_lines=$((total_lines + file_lines))
done < <(find . -type f -name "*.dart")

echo "----------------------------------"
echo "Total lines in all Dart files: $total_lines"

