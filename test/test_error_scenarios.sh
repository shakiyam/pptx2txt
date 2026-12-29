#!/bin/bash
set -Eeu -o pipefail

cd "$(dirname "$0")"

echo "Testing error scenarios for pptx2txt.py - Expected ideal behavior"
echo "================================================================="
echo

FAILED_TESTS=0
# Keep fixtures in the directory mounted by both container wrappers.
TEMP_DIR=$(mktemp -d ./tmp.XXXXXXXXXX)
trap 'rm -rf "$TEMP_DIR"' EXIT

# Function to run a test and check both exit code and output
run_test() {
  local test_name="$1"
  local command="$2"
  local expected_exit_code="$3"
  local expected_stderr_pattern="$4"
  local test_description="$5"

  echo "=== $test_name ==="
  echo "Description: $test_description"

  # Run command and capture output
  local actual_exit_code=0
  local stderr_file="$TEMP_DIR/stderr.txt"

  # Run command with both stdout and stderr captured together
  if $command &>"$stderr_file"; then
    actual_exit_code=0
  else
    actual_exit_code=$?
  fi

  # Check exit code
  local exit_code_pass=false
  if [ $actual_exit_code -eq "$expected_exit_code" ]; then
    exit_code_pass=true
    echo "✓ Exit code: $actual_exit_code (expected: $expected_exit_code)"
  else
    echo "✗ Exit code: $actual_exit_code (expected: $expected_exit_code)"
  fi

  # Check stderr content
  local stderr_content
  stderr_content=$(cat "$stderr_file")
  if [ -n "$expected_stderr_pattern" ]; then
    if grep -qi "$expected_stderr_pattern" "$stderr_file"; then
      echo "✓ Expected message pattern found: '$expected_stderr_pattern'"
    else
      echo "✗ Expected message pattern NOT found: '$expected_stderr_pattern'"
      echo "  Current output:"
      echo "$stderr_content" | head -5 | sed 's/^/    /'
      exit_code_pass=false
    fi
  fi

  # Check that Python stack traces should NOT appear
  if grep -q "Traceback" "$stderr_file"; then
    echo "✗ Python stack trace found - not user-friendly!"
    exit_code_pass=false
  else
    echo "✓ No Python stack trace (user-friendly)"
  fi

  # Check that line endings are not converted to CRLF
  if grep -q $'\r' "$stderr_file"; then
    echo "✗ Carriage return found in output"
    exit_code_pass=false
  else
    echo "✓ LF line endings"
  fi

  if [ "$exit_code_pass" = false ]; then
    FAILED_TESTS=$((FAILED_TESTS + 1))
  fi

  echo
}

# Test 1: No arguments
run_test "Test 1: No arguments" \
  "../pptx2txt" \
  "1" \
  "ERROR: No input files specified" \
  "Should show error message when no arguments provided"

# Test 2: Nonexistent file
run_test "Test 2: Nonexistent file" \
  "../pptx2txt nonexistent.pptx" \
  "1" \
  "ERROR: File not found: nonexistent.pptx" \
  "Should show file not found message"

# Test 3: Invalid PPTX file (using pre-created invalid.pptx)
run_test "Test 3: Invalid PPTX file" \
  "../pptx2txt invalid.pptx" \
  "1" \
  "ERROR: Invalid PPTX file: invalid.pptx" \
  "Should show invalid file format message"

# Test 4: Write permission error (using pre-created write_test.txt directory)
run_test "Test 4: Write permission error" \
  "../pptx2txt write_test.pptx" \
  "1" \
  "Cannot write\\|Permission denied\\|unable to write.*write_test.txt\\|Is a directory" \
  "Should show write permission error"

# Test 5: Valid file processing
run_test "Test 5: Valid file processing" \
  "../pptx2txt sample1.pptx" \
  "0" \
  "was saved" \
  "Should process file successfully with success message"
rm -f sample1.txt

../pptx2txt_dev python3 create_crc_test_files.py "$TEMP_DIR"

run_test "Test 6: Damaged media" \
  "../pptx2txt $TEMP_DIR/media.pptx" \
  "1" \
  "Bad CRC-32 for file 'ppt/media/" \
  "Should report the CRC error by default"

run_test "Test 7: Skip damaged media" \
  "../pptx2txt --skip-media $TEMP_DIR/media.pptx" \
  "0" \
  "was saved" \
  "Should extract the original slide text without reading media"
printf '%s\n' '--- Slide 1 ---' 'Slide text' | diff - "$TEMP_DIR/media.txt"

run_test "Test 8: Damaged slide" \
  "../pptx2txt --skip-media $TEMP_DIR/slide.pptx" \
  "1" \
  "Bad CRC-32 for file 'ppt/slides/" \
  "Should still report CRC errors in slides"

echo "========================================="
echo "Test Summary: $((8 - FAILED_TESTS))/8 tests passed"
if [ $FAILED_TESTS -gt 0 ]; then
  echo "Failed tests: $FAILED_TESTS"
  exit 1
fi
