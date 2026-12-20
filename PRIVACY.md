# Privacy

Meltemi Birds collects no data.

- No tracking, no analytics, no advertising, no accounts and no third-party code.
- All birds, photos, sounds, videos and maps are inside the app. Looking at them asks no server.
- Your country, place, journal, favourites and language are stored in the app's own folder on your device. Your device backup may include them.
- **Location** is optional. The app reads it once, when you tap "Use my location", finds the country on the device and rounds the position to about a kilometre. You can pick a country from the list instead.
- **Weather forecast** is off until you turn it on. Then your device asks the Norwegian Meteorological Institute (`api.met.no`) directly. It sends the rounded position and the app's name. MET Norway also sees your IP address, as any website does. Turning the forecast off deletes the downloaded forecast.
- **Links** to Wikipedia, Wikimedia Commons and Apple Maps open only when you tap them, in the browser or in Maps.
- The Live Activity is updated on your device. There is no push server.
- If you have an Apple Watch, the iPhone and the watch exchange your data directly through Apple's WatchConnectivity.
- Deleting the app deletes its data.

The privacy manifest (`Shared/Resources/PrivacyInfo.xcprivacy`) declares no tracking and no collected data types. The app can check its own bundle for tracking code under Settings, Privacy.
