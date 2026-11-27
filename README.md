# Argus

Argus is a command-line tool that tests native macOS apps from end to end.
It reads the user interface through the macOS Accessibility API.
It runs tests that you write as JSON files.

Argus is made for AI agents first. Each command prints one JSON object on stdout.
Logs go to stderr. Each error has a code, a cause, and a fix.

## Requirements

- macOS 14 or later.
- Swift 6.2 or later.
- Accessibility permission for the terminal that runs Argus.
- Screen Recording permission for the terminal that runs Argus. Argus needs it for screenshots and failure evidence.

## Install

1. Build and install the binary:

   ```sh
   make install
   ```

   This puts `argus` in `~/.local/bin`. To use a different location, set `PREFIX`:

   ```sh
   make install PREFIX=/usr/local
   ```

2. Make sure that the install directory is in your `PATH`.
3. Do a check of the permissions and the GUI session:

   ```sh
   argus doctor
   ```

4. If a permission is missing, show the system prompts:

   ```sh
   argus doctor --request-permissions
   ```

5. Give the permissions in System Settings > Privacy & Security.

To remove the binary, run `make uninstall`.

## Write and run a test

1. Start the app that you want to test.
2. Find the bundle ID of the app:

   ```sh
   argus apps
   ```

3. Get the actionable elements and their selectors:

   ```sh
   argus inspect --app com.example.MyApp
   ```

   Use the `selectorCandidates` values in your tests.
   Do not use the `snapshotId` values. They are valid only in that output.

4. Write a test file. The file name must end in `.test.json`.
5. Do a check of the file. This step does no GUI actions:

   ```sh
   argus validate my.test.json
   ```

6. Run the test:

   ```sh
   argus run my.test.json
   ```

7. Read `report.json` in the artifacts directory.

## Commands

| Command | Function |
|---|---|
| `argus doctor` | Checks the OS version, the permissions, and the GUI session. |
| `argus apps` | Lists the running apps with bundle ID, process ID, and Accessibility status. |
| `argus inspect --app <app>` | Lists the actionable elements with properties, bounds, and selector candidates. |
| `argus tree --app <app>` | Exports the full Accessibility tree as nested JSON. |
| `argus screenshot --annotate` | Captures a PNG and puts numbered boxes on the elements. |
| `argus schema --kind <kind>` | Prints the JSON Schema for `test`, `registry`, or `report`. |
| `argus validate <path>` | Does static checks on test and registry files. Does no GUI actions. |
| `argus prepare <file>` | Runs only the `prepare` phase of a test. |
| `argus run <file or directory>` | Runs one test, or all tests in a directory, one at a time. |

All commands accept `--format json` (default) or `--format text`.
Use `--quiet` to stop the logs on stderr.
Run `argus <command> --help` to see all options.

### Useful options

- `--app <bundle ID or name>` or `--pid <process ID>`: selects the target app.
- `--window <title>`: limits the command to one window. The title must match exactly.
- `--menu-bar`: includes the menu bar in `inspect` and `tree`. Use it to find titles for `menuClick`.
- `--out <path>`: writes the output of `inspect` or `tree` to a file. Stdout then shows only a summary.
- `--artifacts <directory>`: sets where `run` and `prepare` write reports and evidence.
- `--timeout <ms>`: sets a maximum duration for each test in `run` and `prepare`.
- `--dry-run`: makes `prepare` report what `removePath` and `closeApp` will change. It changes nothing.

## Test files

A test file is a JSON object. Paths in a file are relative to that file.

```json
{
  "schemaVersion": "1",
  "name": "Save writes the typed name to disk",
  "app": { "bundleId": "com.example.MyApp" },
  "registry": "my.elements.json",
  "ownedPaths": ["~/Library/Caches/com.example.MyApp"],
  "prepare": [
    { "removePath": { "path": "~/Library/Caches/com.example.MyApp/saved.txt" } },
    { "launchApp": { "waitReadyMs": 20000 } },
    { "focusApp": {} }
  ],
  "steps": [
    { "typeText": { "target": "field.name", "text": "hello" } },
    { "click": { "target": "button.save" } }
  ],
  "expect": {
    "fileExists": { "path": "~/Library/Caches/com.example.MyApp/saved.txt", "contentContains": "hello" },
    "timeoutMs": 3000
  },
  "cleanup": [{ "closeApp": { "force": true } }]
}
```

### Phases

Argus runs the phases in this sequence:

1. `prepare`: puts the app and the file system into a known state.
2. `steps`: does the actions of the test.
3. `expect`: does a check of the result. It waits until the condition is true or the time ends.
4. `cleanup`: runs at the end, also when the test fails.

Other fields:

- `app`: identifies the app by `bundleId` or by `path` to the `.app` bundle.
- `ownedPaths`: lists the paths that the test can remove. `removePath` can remove only paths in this list.
- `settings`: changes the default timeouts and the poll interval.
- `invariants`: lists conditions that must stay true during the test.
- `recovery`: lists rules for known dialogs and focus loss. A rule has a `when` condition, `actions`, and a `resume` mode.
- `onFailure`: sets the evidence that Argus captures when a test fails.

For the full format, run `argus schema --kind test`.

### Actions

Each action is an object with one key.

| Action | Function |
|---|---|
| `launchApp` | Starts the app and waits until it is ready. |
| `closeApp` | Closes the app. Set `force` to stop it if it does not close. |
| `focusApp` | Brings the app to the front. |
| `click`, `doubleClick` | Clicks an element. |
| `menuClick` | Clicks a menu item by its path, for example `["File", "Save"]`. |
| `typeText` | Types text into an element. Set `sensitive` to hide the text in reports. |
| `clearText` | Removes the text from an element. |
| `pressKey` | Presses a key or a key combination. |
| `scroll` | Scrolls an element `up`, `down`, `left`, or `right`. |
| `drag` | Drags from one element to another element. |
| `waitFor` | Waits until a condition is true. |
| `assert` | Does a check of a condition. The test fails if the condition is false. |
| `wait` | Waits for a fixed number of milliseconds. Use `waitFor` when possible. |
| `removePath` | Removes a file or directory in `ownedPaths`. |

Some actions accept a `strategy`: `ax`, `mouse`, `keys`, or `setValue`.

### Conditions

- Element state: `exists`, `notExists`, `visible`, `enabled`, `focused`, `selected`.
- Element content: `valueEquals`, `titleEquals`, `textContains`.
- Logic: `all`, `any`, `not`.
- File system: `fileExists`, `fileNotExists`, `directoryExists`.
- Process: `processRunning`, `processNotRunning`, `appFocused`.

### Targets and registries

A target is a registry name or an inline selector.

An inline selector matches Accessibility properties exactly.
The properties are `role`, `subrole`, `identifier`, `title`, `description`, `value`, and `placeholder`.
Use `within` to limit the search to a unique ancestor element.

```json
{ "role": "AXButton", "identifier": "saveButton" }
```

A registry file gives names to selectors. Its file name must end in `.elements.json`.
Many tests can use the same registry.

```json
{
  "schemaVersion": "1",
  "elements": {
    "button.save": { "role": "AXButton", "identifier": "saveButton" },
    "label.status": { "role": "AXStaticText", "identifier": "statusLabel", "within": "window.main" }
  }
}
```

## Reports and exit codes

`argus run` writes `report.json` in the artifacts directory.
If a test fails, Argus also writes screenshots and logs in `failures/` and `logs/`.
A suite gets one subdirectory for each test.
The default artifacts directory is `artifacts/run-<timestamp>`.

| Exit code | Meaning |
|---|---|
| 0 | All tests passed. |
| 1 | A test failed. |
| 2 | The arguments or the configuration are not valid. |
| 3 | The test is blocked. For example, Argus cannot find the app. |
| 4 | Runtime error. This includes missing permissions. |
| 5 | Timeout. |

For a suite, the exit code is the most serious status:
error (4), then timeout (5), then blocked (3), then failed (1).

## Development

| Command | Function |
|---|---|
| `make build` | Makes a debug build. |
| `make test` | Runs the unit tests. They need no GUI and no permissions. |
| `make fixture` | Builds the SwiftUI fixture app for the end-to-end tests. |
| `make e2e` | Runs the end-to-end tests against the fixture app. They need Accessibility and Screen Recording permissions. |
| `make clean` | Removes the build outputs and the artifacts. |

The end-to-end tests are in `e2e/`. They are also good examples of test files.
