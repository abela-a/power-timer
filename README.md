# Power Timer

A small Windows app that controls what happens when you close the laptop lid, how long the laptop waits before it sleeps, and how long it stays asleep before it hibernates. It changes the active power plan through `powercfg`.

## Run

Double-click `Power Timer.bat`.

## Use

- Each setting has its own value for **Plugged in** and **On battery**.
- **When I close the lid** can be set to Do nothing, Sleep, Hibernate or Shut down.
- Timeouts are in minutes. 0 means never.
- **Preset** fills in: lid close does nothing, sleep after 3 minutes, hibernate 10 minutes later. Click **Apply** to save it.
- **Windows default** fills in the Windows factory values for the active plan, read from the registry (for the Balanced plan usually: lid close sleeps, sleep after 30 minutes plugged in and 15 on battery, never hibernate). Click **Apply** to save it. Plans you created yourself use the Balanced defaults.
- **Apply** saves the values, **Refresh** reloads what Windows currently uses, and **Advanced** opens Power Options.
- Changes affect only the active power plan, which is shown at the top.

## Notes

- On Modern Standby laptops, the hibernate timer starts counting when the laptop goes to sleep.
- With the lid action set to Do nothing, the laptop sleeps only through the idle timer. Apps that keep the system awake (video playback, calls, some downloads) can delay or block that. `powercfg /requests` shows what is keeping it awake.
- The lid action is hidden in Power Options on some laptops. The app still reads and changes it.
