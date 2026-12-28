# Tests Directory

This directory contains all test files, demo scripts, and test-related documentation for the natural language process modeling system.

## File Organization

### Test Files (`test_*.pl`)
- `test_process_model.pl` - Core process model unit tests
- `test_integrated_system.pl` - Integration tests for complete system
- `test_parser_processes.pl` - Natural language parser tests with process descriptions
- `test_stopword_filter.pl` - Stopword filtering functionality tests
- `simple_integration_test.pl` - Simple integration test example

### Demo Files (`*_demo.pl`)
- `simple_demo.pl` - Basic demonstration of system capabilities
- `working_demo.pl` - Comprehensive system demonstration with all features
- `final_demo.pl` - Complete system demonstration for presentations

### Test Runner
- `run_tests.pl` - Main test runner script that executes all tests

### Debug Files
- `debug_streaming.pl` - Debug script for streaming domain parsing issues

### Test Data
- `processes.pl` - Test process definitions and examples
- `visualization.md` - Process graph visualization specification and status

## Usage Examples

### Running Tests

From project root:

```bash
# Run all tests
swipl -s tests/run_tests.pl

# Run workflow-engine coverage gate
swipl -q -s tests/run_coverage_gate.pl

# Run individual demo
swipl -g "consult('tests/simple_demo'), simple_demo, halt."

# Run comprehensive demo
swipl -g "consult('tests/working_demo'), complete_demo, halt."

# Test integration
swipl -g "consult('tests/test_integrated_system'), test_main, halt."

# Debug streaming issues
swipl -g "consult('tests/debug_streaming'), test_streaming, halt."
```

### From Interactive Prolog

```prolog
?- consult('tests/simple_demo').
?- simple_demo.

?- consult('tests/working_demo').
?- complete_demo.
```

## Path References

All test files use relative paths to reference source code:
- `../src/` - Source code modules
- `../examples/` - Example files
- Current directory for test data (e.g., `processes.pl`)

## Integration with Source

The test files properly import and test:
- `src/kernel/process_model.pl` - Core process modeling engine
- `src/kernel/natural_language_parser.pl` - Natural language parsing
- `../src/process_helpers.pl` - Helper utilities

## Test Coverage

The test suite covers:
- ✅ Natural language parsing accuracy (70% success rate)
- ✅ Process model validation and ordering
- ✅ Object lifecycle tracking
- ✅ Stopword filtering functionality
- ✅ Integration between all system components
- ✅ Visualization system generation
- ✅ Multi-domain process handling

## Continuous Testing

Run the test suite after any changes to:
- Source code in `src/`
- Process examples in `examples/`
- Test specifications in this directory

For workflow-engine changes, also run the coverage gate:

```bash
swipl -q -s tests/run_coverage_gate.pl
```

You can raise the minimum required coverage for `src/kernel/process_model.pl` by
setting `SEMPL_PROCESS_MODEL_COVERAGE_MIN`, for example:

```bash
SEMPL_PROCESS_MODEL_COVERAGE_MIN=45.0 swipl -q -s tests/run_coverage_gate.pl
```

You can also raise the visualizer floor with `SEMPL_PROCESS_VISUALIZER_COVERAGE_MIN`:

```bash
SEMPL_PROCESS_VISUALIZER_COVERAGE_MIN=55.0 swipl -q -s tests/run_coverage_gate.pl
```

The default gate currently enforces a `44.0%` minimum clause coverage for
`src/kernel/process_model.pl` and a `50.0%` minimum clause coverage for
`src/kernel/process_visualizer.pl`.