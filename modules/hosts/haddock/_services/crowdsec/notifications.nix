{ ... }:

{
    services.crowdsec.settings = {
        notifications = [
            {
                type = "email";
                name = "auditd_email";
                log_level = "info";
                # Nearby alerts are batched to avoid an email storm during one event.
                group_wait = "30s";
                group_threshold = 10;
                max_retry = 3;
                timeout = "20s";
                sender_name = "CrowdSec";
                sender_email = "haddock@mailbox.org";
                email_subject = "Auditd Detected Suspicious Activity";
                receiver_emails = [ "root@localhost" ];
                smtp_host = "127.0.0.1";
                smtp_port = 25;
                encryption_type = "none";
                auth_type = "none";
                # The email plugin renders this field as HTML. Each row
                # represents one alert and uses its first event for
                # context. The Events column shows the full event count.
                # Inline styles keep the layout intact in mail clients.
                format = # html
                    ''
                        <html>
                        <body style="margin: 0; padding: 16px; background: #f9fafb; font-family: -apple-system, 'Segoe UI', Helvetica, Arial, sans-serif; color: #111827;">
                          <div style="max-width: 960px; margin: 0 auto; background: #ffffff; border: 1px solid #e5e7eb; border-radius: 8px; overflow: hidden;">
                            <div style="padding: 14px 18px; background: #991b1b; color: #ffffff;">
                              <div style="font-size: 16px; font-weight: 600;">Auditd detected suspicious activity</div>
                              <div style="font-size: 12px; opacity: 0.85;">{{ len . }} alert(s) on haddock, sorted by event count. Inspect one with <code>cscli alerts inspect -d &lt;ID&gt;</code>.</div>
                            </div>
                            <table style="width: 100%; border-collapse: collapse; font-size: 13px;">
                              <thead>
                                <tr>
                                  <th style="text-align: left; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">ID</th>
                                  <th style="text-align: left; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">Scenario</th>
                                  <th style="text-align: left; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">Executable</th>
                                  <th style="text-align: left; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">User</th>
                                  <th style="text-align: left; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">PID</th>
                                  <th style="text-align: left; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">PPID</th>
                                  <th style="text-align: right; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">Events</th>
                                  <th style="text-align: left; padding: 8px 10px; background: #f3f4f6; color: #374151; font-size: 12px; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 2px solid #d1d5db;">Time</th>
                                </tr>
                              </thead>
                              <tbody>
                                {{/* Sprig cannot sort alert objects directly. Invert and zero-pad the event count so alphabetically sorted keys produce descending counts. The sequence suffix keeps equal-sized alerts unique. */}}
                                {{ $alerts := dict }}
                                {{ $sequence := 0 }}
                                {{ range . }}
                                {{ $_ := set $alerts (printf "%09d-%09d" (sub 999999999 (len .Events)) $sequence) . }}
                                {{ $sequence = add1 $sequence }}
                                {{ end }}
                                {{ range keys $alerts | sortAlpha }}
                                {{ $alert := get $alerts . }}
                                {{ $event := index $alert.Events 0 }}
                                <tr>
                                  <td style="text-align: left; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;">{{ $alert.ID }}</td>
                                  <td style="text-align: left; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;">{{ $alert.Scenario | HTMLEscape }}</td>
                                  <td style="text-align: left; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;"><code style="font-size: 12px; word-break: break-all;">{{ $event.GetMeta "exe" | HTMLEscape }}</code></td>
                                  <td style="text-align: left; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;">{{ $event.GetMeta "str_UID" | HTMLEscape }}</td>
                                  <td style="text-align: left; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;">{{ $event.GetMeta "pid" | HTMLEscape }}</td>
                                  <td style="text-align: left; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;">{{ $event.GetMeta "ppid" | HTMLEscape }}</td>
                                  <td style="text-align: right; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;">{{ len $alert.Events }}</td>
                                  <td style="text-align: left; padding: 8px 10px; border-bottom: 1px solid #e5e7eb; vertical-align: top;">{{ $event.Timestamp }}</td>
                                </tr>
                                {{ end }}
                              </tbody>
                            </table>
                          </div>
                        </body>
                        </html>
                    '';
            }
        ];
        # Email every auditd scenario, including local replacements for
        # upstream rules that assume FHS executable paths.
        profiles = [
            {
                name = "auditd_email_notification";
                filters = [
                    "Alert.GetScenario() startsWith 'crowdsecurity/auditd-' || Alert.GetScenario() startsWith 'local/auditd-'"
                ];
                decisions = [ ];
                notifications = [ "auditd_email" ];
                on_success = "break";
            }
            # Keep the module's default remediation profiles: defining
            # a notification profile replaces the entire default list.
            {
                name = "default_ip_remediation";
                filters = [
                    "Alert.Remediation == true && Alert.GetScope() == 'Ip'"
                ];
                decisions = [
                    {
                        type = "ban";
                        duration = "4h";
                    }
                ];
                on_success = "break";
            }
            {
                name = "default_range_remediation";
                filters = [
                    "Alert.Remediation == true && Alert.GetScope() == 'Range'"
                ];
                decisions = [
                    {
                        type = "ban";
                        duration = "4h";
                    }
                ];
                on_success = "break";
            }
        ];
    };
}
