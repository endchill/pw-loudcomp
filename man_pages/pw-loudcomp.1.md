---
name: pw-loudcomp
section: 1
date: 2026-12-06
---

# NAME

**pw-loudcomp** - Loudness compensation for PipeWire

# SYNOPSIS

**pw-loudcomp** _command_

# DESCRIPTION

**pw-loudcomp** is a simple Bash script that automates setting up, connecting, and adjusting the volume of LSP Loudness Compensation.

# COMMANDS

---

- **start-daemon**
  Starts the daemon; it is recommended to use the systemd service instead.

- **stop-daemon**
  Stops the daemon; it is recommended to use the systemd service instead.

- **start-socket**
  Starts the socket; it is recommended to use the systemd socket instead.

- **stop-socket**
  Stops the socket; it is recommended to use the systemd socket instead.

- **reload**
  Manually reloads the configuration instead of restarting the daemon.

- **create-config**
  Manually creates a configuration file.

- **set-input-gain** _value_
  Sets an input gain value or increases it or decreases it.

- **set-volume** _value_
  Sets a volume value or increases it or decreases it.

- **set-mute** _state_
  Specifies whether to mute or unmute the output device.

- **set-curve-state** _state_
  Specifies whether to enable or disable the correction curve.

- **-c**, **--config** _filepath_
  Sets a custom config filepath.

- **-h**, **--help**
  Displays the help message.

- **-v**, **--verbose**
  Enables verbose logs.

- **set** _property_ _raw_value_
  Directly sets a value for any LSP loudness compensation symbol parameter.

---

# ARGUMENTS

---

- **2(+/-)**
  Sets an exact value for **set-volume** and **set-input-gain**.

- **2%(+/-)**
  Increases or decreases the value relatively for **set-volume** and **set-input-gain**.

- **1/0/toggle**
  Sets a state for **set-mute-state** and **set-curve-state**.

---

# SEE ALSO

pw-loudcomp(5)
