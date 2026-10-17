# Ride join link (Gabung lewat link / QR)

Accepted 17 October 2026 after comparing group-ride apps: Cardo lets riders
join a group by sharing a link, and pilot Clubs coordinate in WhatsApp
groups. Domain rules live in `docs/domain-model.md` → "Ride join link".

## Leader

Ride detail → Rencana & koordinasi → **Bagikan link gabung** (Leader only,
not for Completed/Cancelled Rides) opens a sheet with:

- a warning that anyone with the link can join and see the group while riding;
- a QR code of the public link (white background, so it scans in dark mode);
- the code shown as `XXXX-XXXX`;
- **Kirim ke WhatsApp** (opens `wa.me` with the message; copies it if WhatsApp
  does not open), **Salin link**, and **Ganti link** (confirms, then old link
  and code stop working; Riders already in stay in).

## Rider

- Tapping the link in WhatsApp opens `site/gabung/` → "Buka di aplikasi
  CommRide" (`commride://gabung/CODE`). Scanning the QR with the phone camera
  does the same.
- Without the app link: Ride tab → **Gabung pakai kode** accepts the code or a
  pasted link.
- **Gabung Ride** shows Club, title, departure, Leader and participant count,
  then **Ikut Ride ini**. Location is still only shared after the Rider turns it
  on during the Active Ride.
- Guests (not Club members) see the Ride in the Ride tab marked **Tamu**.

## Not yet

- Android App Links / iOS Universal Links on a CommRide-owned domain (the
  GitHub Pages project path cannot host `/.well-known`).
- Guest Rides on Beranda; the Ride tab lists them.
- Rate limiting on code guessing (8 characters from 31 symbols).
