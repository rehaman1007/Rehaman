<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>${(mailSubject!"FinCore Notification")?html}</title>
  </head>
  <body
    style="
      margin: 0;
      padding: 20px 14px;
      background: #ffffff;
      font-family: &quot;Times New Roman&quot;, Times, serif;
    "
  >
    <table width="100%" cellpadding="0" cellspacing="0" border="0">
      <tr>
        <td align="center">
          <div
            style="
              position: relative;
              width: 100%;
              max-width: 820px;
              overflow: hidden;
              margin: auto;
              border-radius: 28px;
              background:
                radial-gradient(
                  circle at top right,
                  rgba(128, 0, 255, 0.32) 0%,
                  rgba(128, 0, 255, 0.2) 25%,
                  rgba(156, 92, 255, 0.14) 48%,
                  transparent 72%
                ),
                linear-gradient(
                  135deg,
                  #faf7ff 0%,
                  #f3e9ff 18%,
                  #e9d5ff 40%,
                  #d8b7ff 62%,
                  #c08dff 82%,
                  #9c63ff 100%
                );
            "
          >
            <!-- TOP RIGHT CIRCLE LINES -->
            <div
              style="
                position: absolute;
                top: -160px;
                right: -70px;
                width: 420px;
                height: 420px;
                border-radius: 50%;
                box-shadow:
                  0 0 0 1px rgba(128, 0, 255, 0.03),
                  0 0 0 12px rgba(128, 0, 255, 0.025),
                  0 0 0 24px rgba(128, 0, 255, 0.025),
                  0 0 0 36px rgba(128, 0, 255, 0.025),
                  0 0 0 48px rgba(128, 0, 255, 0.025);
              "
            ></div>

            <!-- BOTTOM WAVES -->
            <div style="position: absolute; left: -20%; bottom: -10px; width: 140%; height: 200px; background: rgba(216, 183, 255, 0.2); border-radius: 50%;"></div>
            <div style="position: absolute; left: -15%; bottom: -35px; width: 135%; height: 190px; background: rgba(192, 141, 255, 0.14); border-radius: 50%;"></div>
            <div style="position: absolute; left: -10%; bottom: -55px; width: 130%; height: 200px; background: rgba(156, 99, 255, 0.08); border-radius: 50%;"></div>

            <div style="position: relative; z-index: 2">
              <!-- CENTERED HEADER -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td align="center" style="padding: 20px 24px 14px 24px">
                    <table cellpadding="0" cellspacing="0" border="0" style="margin: 0 auto">
                      <tr>
                        <td valign="middle" style="padding-right: 10px">
                          <img
                            src="https://fincore.sbi/assets/Fincore_transperent-CuH99SR4.svg"
                            alt="Fincore Logo"
                            width="68"
                            height="68"
                            style="display: block; width: 68px; height: 68px; border: 0; outline: none; text-decoration: none;"
                          />
                        </td>
                        <td valign="middle" align="left">
                          <img
                            src="https://fincore.sbi/assets/Fincore_title-Hef-qsF5.png"
                            alt="Fincore"
                            width="135"
                            style="display: block; width: 135px; height: auto; border: 0; outline: none; text-decoration: none;"
                          />
                          <div style="font-size: 11px; opacity: 0.82; font-weight: 700; margin-top: 4px; color: #1f1235;">
                            Insight Driven General Ledger
                          </div>
                        </td>
                      </tr>
                    </table>
                  </td>
                </tr>
              </table>

              <!-- CLEAN MAIL CARD -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td align="center" style="padding: 0 26px 14px 26px">
                    <table
                      width="100%"
                      cellpadding="0"
                      cellspacing="0"
                      border="0"
                      style="
                        background: rgba(255, 255, 255, 0.42);
                        backdrop-filter: blur(20px);
                        -webkit-backdrop-filter: blur(20px);
                        border: 1px solid rgba(255, 255, 255, 0.5);
                        border-radius: 24px;
                        overflow: hidden;
                        box-shadow: 0 8px 32px rgba(31, 38, 135, 0.16);
                      "
                    >
                      <tr>
                        <td align="left" style="padding: 32px 38px 26px 38px; font-size: 16px; line-height: 25px; color: #111111; font-family: &quot;Times New Roman&quot;, Times, serif;">
                          <!-- GREETING -->
                          <div style="font-size: 19px; font-weight: bold; margin-bottom: 16px;">
                            Dear ${(recipientName!"User")?html},
                          </div>

                          <!-- BODY -->
                          <div style="font-size: 16px; line-height: 26px; margin-bottom: 24px; min-height: 80px; word-break: break-word;">
                            ${(mailBody!"")?html?replace("\r\n", "<br/>")?replace("\n", "<br/>")}
                          </div>

                          <!-- COMPACT DEFAULT SIGNATURE -->
                          <div style="margin-top: 20px; padding-top: 14px; border-top: 1px solid rgba(124, 58, 237, 0.16); font-size: 13px; line-height: 18px; color: #2b2b2b;">
                            <div>Warm regards,</div>
                            <div style="margin-top: 3px;">
                              <strong style="color: #3b0764; font-size: 13.5px;">FinCore System</strong>
                              <span style="font-size: 12px; color: #555555;"> | State Bank of India</span>
                            </div>
                          </div>
                        </td>
                      </tr>
                    </table>
                  </td>
                </tr>
              </table>

              <!-- OUTSIDE FOOTER: SYSTEM NOTICE & COPYRIGHT -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td align="center" style="padding: 0 28px 22px 28px; font-family: &quot;Times New Roman&quot;, Times, serif;">
                    <div
                      style="
                        padding: 7px 14px;
                        background: rgba(255, 255, 255, 0.34);
                        border: 1px solid rgba(255, 255, 255, 0.42);
                        border-radius: 10px;
                        font-size: 11.5px;
                        line-height: 16px;
                        color: #2b144d;
                        text-align: center;
                      "
                    >
                      <strong>Note:</strong> This is a system-generated email from
                      <strong>FinCore</strong>. Please <strong>do not reply</strong> to
                      this message. For assistance, contact the FinCore Support Desk.
                    </div>
                    <div style="margin-top: 9px; font-size: 11px; line-height: 15px; color: #2b144d; opacity: 0.88; text-align: center;">
                      © 2026 State Bank of India. All rights reserved.
                    </div>
                  </td>
                </tr>
              </table>
            </div>
          </div>
        </td>
      </tr>
    </table>
  </body>
</html>


const buildPreviewHtml = ({ greeting, subject, body }) => {
  const safeGreeting = escapeHtml(greeting || "User");
  const safeSubject = escapeHtml(subject || "FinCore Notification");
  const safeBody = escapeHtml(
    body || "Your email body will appear here...",
  )
    .replace(/\r\n/g, "<br/>")
    .replace(/\n/g, "<br/>");

  return `<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>${safeSubject}</title>
  </head>
  <body
    style="
      margin: 0;
      padding: 20px 14px;
      background: #ffffff;
      font-family: &quot;Times New Roman&quot;, Times, serif;
    "
  >
    <table width="100%" cellpadding="0" cellspacing="0" border="0">
      <tr>
        <td align="center">
          <div
            style="
              position: relative;
              width: 100%;
              max-width: 820px;
              overflow: hidden;
              margin: auto;
              border-radius: 28px;
              background:
                radial-gradient(
                  circle at top right,
                  rgba(128, 0, 255, 0.32) 0%,
                  rgba(128, 0, 255, 0.2) 25%,
                  rgba(156, 92, 255, 0.14) 48%,
                  transparent 72%
                ),
                linear-gradient(
                  135deg,
                  #faf7ff 0%,
                  #f3e9ff 18%,
                  #e9d5ff 40%,
                  #d8b7ff 62%,
                  #c08dff 82%,
                  #9c63ff 100%
                );
            "
          >
            <!-- TOP RIGHT CIRCLE LINES -->
            <div
              style="
                position: absolute;
                top: -160px;
                right: -70px;
                width: 420px;
                height: 420px;
                border-radius: 50%;
                box-shadow:
                  0 0 0 1px rgba(128, 0, 255, 0.03),
                  0 0 0 12px rgba(128, 0, 255, 0.025),
                  0 0 0 24px rgba(128, 0, 255, 0.025),
                  0 0 0 36px rgba(128, 0, 255, 0.025),
                  0 0 0 48px rgba(128, 0, 255, 0.025);
              "
            ></div>

            <!-- BOTTOM WAVES -->
            <div style="position: absolute; left: -20%; bottom: -10px; width: 140%; height: 200px; background: rgba(216, 183, 255, 0.2); border-radius: 50%;"></div>
            <div style="position: absolute; left: -15%; bottom: -35px; width: 135%; height: 190px; background: rgba(192, 141, 255, 0.14); border-radius: 50%;"></div>
            <div style="position: absolute; left: -10%; bottom: -55px; width: 130%; height: 200px; background: rgba(156, 99, 255, 0.08); border-radius: 50%;"></div>

            <div style="position: relative; z-index: 2">
              <!-- CENTERED HEADER -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td align="center" style="padding: 20px 24px 14px 24px">
                    <table cellpadding="0" cellspacing="0" border="0" style="margin: 0 auto">
                      <tr>
                        <td valign="middle" style="padding-right: 10px">
                          <img
                            src="https://fincore.sbi/assets/Fincore_transperent-CuH99SR4.svg"
                            alt="Fincore Logo"
                            width="68"
                            height="68"
                            style="display: block; width: 68px; height: 68px; border: 0; outline: none; text-decoration: none;"
                          />
                        </td>
                        <td valign="middle" align="left">
                          <img
                            src="https://fincore.sbi/assets/Fincore_title-Hef-qsF5.png"
                            alt="Fincore"
                            width="135"
                            style="display: block; width: 135px; height: auto; border: 0; outline: none; text-decoration: none;"
                          />
                          <div style="font-size: 11px; opacity: 0.82; font-weight: 700; margin-top: 4px; color: #1f1235;">
                            Insight Driven General Ledger
                          </div>
                        </td>
                      </tr>
                    </table>
                  </td>
                </tr>
              </table>

              <!-- CLEAN MAIL CARD -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td align="center" style="padding: 0 26px 14px 26px">
                    <table
                      width="100%"
                      cellpadding="0"
                      cellspacing="0"
                      border="0"
                      style="
                        background: rgba(255, 255, 255, 0.42);
                        backdrop-filter: blur(20px);
                        -webkit-backdrop-filter: blur(20px);
                        border: 1px solid rgba(255, 255, 255, 0.5);
                        border-radius: 24px;
                        overflow: hidden;
                        box-shadow: 0 8px 32px rgba(31, 38, 135, 0.16);
                      "
                    >
                      <tr>
                        <td align="left" style="padding: 32px 38px 26px 38px; font-size: 16px; line-height: 25px; color: #111111; font-family: &quot;Times New Roman&quot;, Times, serif;">
                          <!-- GREETING -->
                          <div style="font-size: 19px; font-weight: bold; margin-bottom: 16px;">
                            Dear ${safeGreeting},
                          </div>

                          <!-- BODY -->
                          <div style="font-size: 16px; line-height: 26px; margin-bottom: 24px; min-height: 80px; word-break: break-word;">
                            ${safeBody}
                          </div>

                          <!-- COMPACT DEFAULT SIGNATURE -->
                          <div style="margin-top: 20px; padding-top: 14px; border-top: 1px solid rgba(124, 58, 237, 0.16); font-size: 13px; line-height: 18px; color: #2b2b2b;">
                            <div>Warm regards,</div>
                            <div style="margin-top: 3px;">
                              <strong style="color: #3b0764; font-size: 13.5px;">FinCore System</strong>
                              <span style="font-size: 12px; color: #555555;"> | State Bank of India</span>
                            </div>
                          </div>
                        </td>
                      </tr>
                    </table>
                  </td>
                </tr>
              </table>

              <!-- OUTSIDE FOOTER: SYSTEM NOTICE & COPYRIGHT -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0">
                <tr>
                  <td align="center" style="padding: 0 28px 22px 28px; font-family: &quot;Times New Roman&quot;, Times, serif;">
                    <div
                      style="
                        padding: 7px 14px;
                        background: rgba(255, 255, 255, 0.34);
                        border: 1px solid rgba(255, 255, 255, 0.42);
                        border-radius: 10px;
                        font-size: 11.5px;
                        line-height: 16px;
                        color: #2b144d;
                        text-align: center;
                      "
                    >
                      <strong>Note:</strong> This is a system-generated email from
                      <strong>FinCore</strong>. Please <strong>do not reply</strong> to
                      this message. For assistance, contact the FinCore Support Desk.
                    </div>
                    <div style="margin-top: 9px; font-size: 11px; line-height: 15px; color: #2b144d; opacity: 0.88; text-align: center;">
                      © 2026 State Bank of India. All rights reserved.
                    </div>
                  </td>
                </tr>
              </table>
            </div>
          </div>
        </td>
      </tr>
    </table>
  </body>
</html>`;
};