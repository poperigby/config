# Media

This is my "media grabbing" suite, managed declaratively with [nixflix](https://github.com/kiriwalawren/nixflix).

1. The *arr apps crawl trackers for media and send requests for the media to qBittorrent
2. qBittorrent retrieves them
3. The *arr apps then hard link them into Jellyfin's media library directory
4. Then you can watch the media in Jellyfin! 🪼🍿

Nixflix configures Sonarr, Radarr, Prowlarr, qBittorrent, Jellyfin and the WireGuard VPN namespace. Bazarr has no nixflix module, so it is a plain NixOS service.

I followed [TRaSH Guides](https://trash-guides.info/Hardlinks/How-to-setup-for/Native/) to get this all working with hard links. Nixflix creates the library and download directories and makes them writable by the `media` group.
