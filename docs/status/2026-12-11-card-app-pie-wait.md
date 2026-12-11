## e2e.card waits for the app pie's answer: in review (branch `card-app-pie-wait`)

Pins round 24 (tick-tock-shell#102) failed `e2e.card` on Ubuntu 26.04 only: "a right-click on a launcher did not open the app-icon pie alone". The same Table commit passed round 23 there, and Arch and 26.10 passed.

- Cause: the step's own timing, not the newer timepiece or themes. In the failed run's log the right-click did open the app pie: "app pie asked for tt-test-app", then "app pie opened by ShowLauncherActions". The second line is logged when context pies answers, and the step read the log a fixed 1.5 s after the click, before it was there (`app_pie= 0`). Context pies had just been started for this step, so its first pie can take longer. More's slice was still found and opened the widget pie (`app_pie_widget=1`), so the pie was up.
- Fix: the step waits until the Table logs the app pie's result (at most 15 s), waits for each slice (More, Widget actions) to exist before clicking it (at most 5 s), and waits for the widget pie to open (at most 15 s), in place of fixed sleeps.
- No change to the Table itself. No interface needs.
