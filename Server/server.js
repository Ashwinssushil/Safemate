const express = require("express");
const { RtcTokenBuilder, RtcRole } = require("agora-access-token");

const app = express();
const port = 3000;

const appId = "f0c6e374ee2448debb3e414a3a2fbd9c"; // Your Agora App ID
const appCertificate = "8443dbe7077747b1b5aee93776ba8441"; // From Agora Console
const channelName = "Safemate";
const expirationTimeInSeconds = 36000; // Token valid for 10 hour (adjust as needed)

app.use(express.json());

app.get("/token", (req, res) => {
    const uid = req.query.uid || 0; // Default to 0 if not provided
    const role = RtcRole.PUBLISHER; // Adjust role if needed

    const currentTimestamp = Math.floor(Date.now() / 1000);
    const expirationTimestamp = currentTimestamp + expirationTimeInSeconds;

    const token = RtcTokenBuilder.buildTokenWithUid(
        appId,
        appCertificate,
        channelName,
        uid,
        role,
        expirationTimestamp
    );

    res.json({ token: token });
});

app.listen(port, () => {
    console.log(`Token server running at http://192.168.1.3:${port}`);
});