#!/bin/bash

#
# oneOS_Hvac Enhanced Climate Controls - Build Script
# Author: https://github.com/Schum-io
# Description: Adds steering wheel heating, front seat heating, ventilation and massage, and rear seat heating to the main climate screen
#

# List of files to copy
FILES_TO_COPY=(
    "app/src/main/res/layout/pager_item_aircondition.xml:apktool_workspace/modified/oneOS_Hvac/res/layout/pager_item_aircondition.xml"
)

# Output colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Starting APK and Magisk module build ===${NC}"

# The password comes from the environment (CI) or from the .env file (local builds)
if [ -z "$KEYSTORE_PASSWORD" ] && [ -f .env ]; then
    KEYSTORE_PASSWORD=$(sed -n 's/^KEYSTORE_PASSWORD=//p' .env)
fi
if [ -z "$KEYSTORE_PASSWORD" ]; then
    echo -e "${RED}Error: KEYSTORE_PASSWORD is not set (environment or .env file)!${NC}"
    exit 1
fi

# Never create a keystore here: a new key silently changes the APK signature
if [ ! -f "oneOS_Hvac.keystore" ]; then
    echo -e "${RED}Error: oneOS_Hvac.keystore not found, see README.md${NC}"
    exit 1
fi

# Remove the old APK file
echo -e "${YELLOW}Removing the old APK file from magisk/system/app/oneOS_Hvac/${NC}"
rm -f ./magisk/system/app/oneOS_Hvac/oneOS_Hvac.apk

# Define the build directory
BUILD_DIR="apktool_workspace/modified/oneOS_Hvac"

# Check that the build directory exists
if [ ! -d "$BUILD_DIR" ]; then
    echo -e "${RED}Error: directory $BUILD_DIR not found!${NC}"
    echo -e "${YELLOW}Unpack the APK file first: apktool d oneOS_Hvac.apk -o $BUILD_DIR${NC}"
    exit 1
fi

# Strips the data binding markup from an XML file
remove_data_binding() {
    local input_file="$1"
    local output_file="$2"
    local temp_file="${output_file}.tmp"
    
    # Use awk to strip the data binding markup
    awk '
        BEGIN { 
            in_data = 0
            after_xml_declaration = 0
            found_root = 0
        }
        # Print the XML declaration
        /^<\?xml/ { 
            print
            after_xml_declaration = 1
            next 
        }
        # Skip the opening <layout> tag
        /<layout>/ { 
            next 
        }
        # Start skipping the <data> block
        /<data>/ { 
            in_data = 1
            next 
        }
        # Stop skipping at </data>
        /<\/data>/ { 
            in_data = 0
            next 
        }
        # Skip the trailing </layout> closing tag
        /<\/layout>$/ { 
            next 
        }
        # Skip blank lines right after the XML declaration
        after_xml_declaration == 1 && /^[[:space:]]*$/ {
            next
        }
        # Print every other line as long as we are not inside the data block
        !in_data { 
            after_xml_declaration = 0
            # Drop the extra indentation of the first real element after the XML declaration (the root element)
            if (found_root == 0 && /<[a-zA-Z]/) {
                found_root = 1
                # Strip the leading whitespace of the root element
                sub(/^[[:space:]]+/, "")
            }
            print 
        }
    ' "$input_file" > "$temp_file"
    
    # Move the temporary file into place
    mv "$temp_file" "$output_file"
}

# Copy the modified files from app/ into apktool_workspace
echo -e "${YELLOW}Copying the modified files...${NC}"

# Copy every file from the list
for file_pair in "${FILES_TO_COPY[@]}"; do
    # Split the pair into source and destination paths
    IFS=':' read -r source_file dest_file <<< "$file_pair"
    
    # Skip comments
    if [[ "$source_file" =~ ^#.*$ ]]; then
        continue
    fi
    
    # Check that the source file exists
    if [ ! -f "$source_file" ]; then
        echo -e "${RED}Warning: file $source_file not found, skipping...${NC}"
        continue
    fi
    
    # Create the destination directory if it does not exist
    dest_dir=$(dirname "$dest_file")
    mkdir -p "$dest_dir"
    
    # Check whether the file is an XML layout file
    if [[ "$source_file" =~ \.xml$ ]] && [[ "$source_file" =~ /res/layout/ ]]; then
        # Strip the data binding markup from XML layout files
        remove_data_binding "$source_file" "$dest_file"
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}  ✓ Copied with data binding stripped: $source_file -> $dest_file${NC}"
        else
            echo -e "${RED}  ✗ Error while copying: $source_file${NC}"
        fi
    else
        # Copy every other file as is
        cp "$source_file" "$dest_file"
        
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}  ✓ Copied: $source_file -> $dest_file${NC}"
        else
            echo -e "${RED}  ✗ Error while copying: $source_file${NC}"
        fi
    fi
done

echo -e "${GREEN}File copying finished${NC}"

# Remove the apktool cache
#
# When the build/ directory exists, apktool considers the resources unchanged
# ("AndroidManifest.xml and resources have not changed"), never runs aapt2
# and builds the APK with the old resources. There is no error - the APK is
# created, signed and shipped in the module with the previous layout. That is
# why the cache is always wiped.
echo -e "${YELLOW}Removing the apktool cache from $BUILD_DIR/build...${NC}"
rm -rf "$BUILD_DIR/build"

# Build the modified APK file from the oneOS_Hvac directory
echo -e "${YELLOW}Building the modified APK file from $BUILD_DIR...${NC}"
apktool b "$BUILD_DIR" -o ./magisk/system/app/oneOS_Hvac/oneOS_Hvac.apk

# Check that the build succeeded
if [ ! -f "./magisk/system/app/oneOS_Hvac/oneOS_Hvac.apk" ]; then
    echo -e "${RED}Error: the APK file was not created!${NC}"
    exit 1
fi

echo -e "${GREEN}APK file built successfully${NC}"

# Sign the APK file
echo -e "${YELLOW}Signing the APK file...${NC}"
jarsigner -verbose -sigalg SHA1withRSA -digestalg SHA1 -keystore oneOS_Hvac.keystore -storepass "$KEYSTORE_PASSWORD" ./magisk/system/app/oneOS_Hvac/oneOS_Hvac.apk oneOS_Hvac

if [ $? -ne 0 ]; then
    echo -e "${RED}Error while signing the APK file!${NC}"
    exit 1
fi

echo -e "${GREEN}APK file signed successfully${NC}"

# Pack the Magisk module; the version comes from magisk/module.prop
./package_module.sh || exit 1

echo -e "${GREEN}=== Build finished successfully! ===${NC}"

# Open Finder with the build directory
if [ -z "$CI" ]; then
    open build
fi
