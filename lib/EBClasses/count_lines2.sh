#!/bin/bash

echo "Counting lines in Dart files..."
echo "------------------------------------------"
printf "%-40s %-10s\n" "Folder/File" "Line Count"
echo "------------------------------------------"

total_lines=0
current_folder=""
folder_total=0

# Find all Dart files, sorted by folder structure
find . -type f -name "*.dart" | sort | while IFS= read -r file; do
  # Extract the folder path
  folder=$(dirname "$file")
  
  # If folder changes, print the folder subtotal
  if [[ "$folder" != "$current_folder" && "$current_folder" != "" ]]; then
    printf "%-40s %-10s\n" "Subtotal for $current_folder:" "$folder_total"
    echo "------------------------------------------"
    folder_total=0
  fi

  # Count lines in the current file
  file_lines=$(wc -l < "$file")
  printf "%-40s %-10s\n" "$file" "$file_lines"

  # Update totals
  folder_total=$((folder_total + file_lines))
  total_lines=$((total_lines + file_lines))
  current_folder="$folder"
done

# Print the last folder's subtotal
if [[ "$current_folder" != "" ]]; then
  printf "%-40s %-10s\n" "Subtotal for $current_folder:" "$folder_total"
  echo "------------------------------------------"
fi

# Print the grand total
printf "%-40s %-10s\n" "Grand Total:" "$total_lines"
echo "------------------------------------------"

