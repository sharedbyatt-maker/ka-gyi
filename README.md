# Ka Gyi · ကကြီး

A Myanmar early-literacy app for ages 3–7. Flutter for Android and iOS, with a phone and tablet layout. Progress is stored on the device. The app has no accounts, ads, analytics, purchases or backend.

## Run locally

Use Flutter 3.29.3 and Dart 3.7.2 to reproduce the locked dependency set.

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## Teaching content

- The 33 records in `assets/data/letters.json` use one open SVG path per pen stroke on a 400 × 360 board. The path order and start points drive the demo, tracing, and numbered reference.
- The tracing engine samples every 2.2 units. Lift and restart at the teal dot to resume. One continuous off-road excursion counts as one miss. Zero misses earns three stars, one to three misses earns two, and four or more earns one. The best result stays in the album.
- World 1 includes က through ည. The parent addition gate protects the local World 2 switch. An eventual purchase integration should replace that switch with entitlement verification.
- Optional local recordings use `assets/audio/1.mp3` through `33.mp3` by letter ID, plus `win.mp3`. Rebuild after adding recordings. Without clips the quiz uses visible words, emoji and a system click. The sound switch mutes playback.
- Padauk Regular is bundled under the SIL Open Font License in `assets/fonts/OFL.txt`. The tiger art was generated for this app.

## Before public distribution

Have a Myanmar literacy teacher review the newly drawn stroke sequences, examples and prompts. Test audio, touch tolerance and typography with children on actual devices. Configure production signing and complete the applicable store privacy and kids-category reviews.
