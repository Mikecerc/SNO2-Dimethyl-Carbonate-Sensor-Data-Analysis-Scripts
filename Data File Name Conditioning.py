import os
import re
import shutil
import sys
from pathlib import Path

def organize_dmc_files(input_dir):
    input_path = Path(input_dir)
    output_path = Path("output")
    output_path.mkdir(parents=True, exist_ok=True)

    # 1. Identify Concentration Folders (20_UNITS_DMC, 30_UNITS_DMC, etc.)
    concentration_folders = [d for d in input_path.iterdir() if d.is_dir() and "UNITS" in d.name.upper()]

    for unit_folder in concentration_folders:
        # Extract unit number (e.g., "20")
        unit_match = re.search(r'(\d+)', unit_folder.name)
        unit_label = f"{unit_match.group(1)} Units DMC" if unit_match else unit_folder.name

        # 2. Collect and Sort Subfolders
        subfolders = []
        for sub in unit_folder.iterdir():
            if sub.is_dir():
                # Extract date (MM_DD) for sorting if available
                date_match = re.search(r'(\d{1,2})_(\d{1,2})', sub.name)
                sort_key = (0, date_match.groups()) if date_match else (1, sub.name)
                subfolders.append((sort_key, sub))
        
        # Sort by date first, then by name for folders without dates
        subfolders.sort(key=lambda x: x[0])

        # 3. Process files within sorted folders
        test_counter = 1
        
        for _, sub_path in subfolders:
            # Get .fig files, exclude 'AMPS', sort
            files = sorted([
                f for f in sub_path.iterdir() 
                if f.suffix.lower() == '.fig' 
                and "AMPS" not in f.name.upper()
            ])
            
            for file_path in files:
                filename = file_path.name
                
                # Regex for Voltage (1-5_V -> 1.5V) and Temp (79c -> 79C)
                volt_match = re.search(r'(\d+)[-.](\d+)_V', filename, re.IGNORECASE)
                temp_match = re.search(r'(\d+)[Cc]', filename)
                
                if volt_match and temp_match:
                    voltage = f"{volt_match.group(1)}.{volt_match.group(2)}V"
                    temp = f"{temp_match.group(1)}C".upper()
                    
                    # Construct new name: [units] Units DMC [voltage] [Temp] Test [Test #].fig
                    new_name = f"{unit_label} Test {test_counter} {voltage} {temp}.fig"
                    
                    shutil.copy2(file_path, output_path / new_name)
                    print(f"Copied: {filename} -> {new_name}")
                    
                    test_counter += 1

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python script_name.py <path_to_data_folder>")
    else:
        target_dir = sys.argv[1]
        if os.path.exists(target_dir):
            organize_dmc_files(target_dir)
            print(f"\nSuccess. Renamed files are in the 'output' folder.")
        else:
            print(f"Error: Path '{target_dir}' not found.")