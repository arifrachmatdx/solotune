![SoloTune](.github/cover.jpg)

# SoloTune

SoloTune is a deliberately simple music player. Users search for a song, play it, and save the ones they like into their own playlists.

Music keeps playing when the app is closed or the screen is off, with controls in the notification. Playlists are stored on the phone, so no account is needed.

**Built with:** Flutter, just_audio, audio_service, SQLite, Dio

## Running it

Song search uses the Spotify API. Create an app in the [Spotify dashboard](https://developer.spotify.com/dashboard) and fill in both values in `lib/config.dart`.

```bash
flutter pub get
flutter run
```
