# Power Timer

A small Windows app for setting how long the laptop waits before it sleeps, and how long it stays asleep before it hibernates. It changes the active power plan through `powercfg`.

## Run

Double-click `Power Timer.bat`.

## Use

- Values are in minutes, set separately for **Plugged in** and **On battery**. 0 means never.
- **Apply** saves the values, **Refresh** reloads what Windows currently uses, and **Advanced** opens Power Options.
- Changes affect only the active power plan, which is shown at the top.

On Modern Standby laptops, the hibernate timer starts counting when the laptop goes to sleep.
