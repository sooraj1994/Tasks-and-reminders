# Tasks and reminders

A to-do list for the [Omarchy](https://omarchy.org) bar. The bar shows how many
tasks are left. Click it to add, edit and complete tasks, give them a start
date and time, and get a notification when it's time to start.

It follows your Omarchy theme and can be used entirely from the keyboard.

## Install

You need Omarchy with its Quickshell-based bar. It was built and tested on
Omarchy 4.6.3.

```bash
omarchy plugin add https://github.com/sooraj1994/Tasks-and-reminders.git --enable
```

Omarchy asks you to confirm, then where on the bar to put the widget. Plugins
run unsandboxed inside the Omarchy shell, so look through the code first.

To move it later:

```bash
omarchy bar move dragowan.tasks --section right
```

### Keyboard shortcut (optional)

Add this to `~/.config/hypr/bindings.lua` to open and close the list with
`Super + F8`:

```lua
o.bind("SUPER + F8", "Tasks", "omarchy-shell dragowan.tasks toggle")
```

If your keyboard's top row sends media keys, F8 may arrive as Play/Pause. Add
this line as well:

```lua
o.bind("SUPER + XF86AudioPlay", "Tasks", "omarchy-shell dragowan.tasks toggle")
```

## Use

Type a task and press `Enter`. The date and time are optional.

| Box | Accepts |
|---|---|
| Date | `2027-01-31`, `today`, `tomorrow`, a weekday such as `fri`, or `+3` for three days from now. Press `↓` or click the icon for a calendar. |
| Time | `15:30`, `1530`, `930` or `3pm`. `24:00` becomes `00:00` the next day. |

A date without a time means 09:00. A time without a date means the next time
the clock reaches it.

| Keys | In the text boxes |
|---|---|
| `Tab` | Next box |
| `↓` | Go to the list (in the date box, open the calendar) |
| `Ctrl + Shift + ←/→` | Select by word |
| `Ctrl + Shift + ↑/↓` | Select to the start or end |
| `Esc` | Close, or stop editing a task |

| Keys | In the list |
|---|---|
| `↑` / `↓` | Move |
| `Space` or `Enter` | Complete or reopen |
| `e` | Edit |
| `x` or `Delete` | Delete |
| `a` or `n` | Back to the add box |
| `Ctrl + Shift + ↑/↓` | Select several tasks |
| `Ctrl + C` | Copy the selected tasks |

Completed tasks stay crossed out until you next open the list, and are then
deleted for good. Deleting can't be undone.

Reminders are sent while you're logged in. One that comes due while the
computer is off or asleep is sent once it's back.

## Your data

Tasks are kept in `~/.local/share/dragowan.tasks/tasks.json` (or under
`$XDG_DATA_HOME`, if set). It's a plain file, and changes you make to it show
up in the widget. The widget doesn't use the network.

## Update or remove

```bash
omarchy plugin update dragowan.tasks
omarchy plugin remove dragowan.tasks
```

After an update, run `omarchy restart shell` if you still see the old version.
Removing the widget leaves your tasks file in place.

## Licence

[MIT](LICENSE)
