const twilio = require('twilio');
const fs = require('fs');
const path = require('path');

class TwilioService {
  constructor() {
    this.apiKeySid = process.env.TWILIO_API_KEY_SID || 'SK9a3b91ce1dc2521a368d20f579125137';
    this.apiKeySecret = process.env.TWILIO_API_KEY_SECRET || '4KrNitZ3rMa2HVpfOqaUdumQjOoJ91Eh';
    this.accountSid = process.env.TWILIO_ACCOUNT_SID || '';
    this.fromPhone = process.env.TWILIO_PHONE_NUMBER || '';
    this.client = null;

    this.init();
  }

  init() {
    this.apiKeySid = process.env.TWILIO_API_KEY_SID || this.apiKeySid;
    this.apiKeySecret = process.env.TWILIO_API_KEY_SECRET || this.apiKeySecret;
    this.accountSid = process.env.TWILIO_ACCOUNT_SID || this.accountSid;
    this.fromPhone = process.env.TWILIO_PHONE_NUMBER || this.fromPhone;

    if (this.apiKeySid && this.apiKeySecret && this.accountSid) {
      try {
        this.client = twilio(this.apiKeySid, this.apiKeySecret, {
          accountSid: this.accountSid
        });
        console.log('✅ Twilio Client initialized successfully with API Key SID!');
      } catch (err) {
        console.error('❌ Twilio initialization error:', err.message);
        this.client = null;
      }
    } else if (this.accountSid && this.apiKeySecret && this.accountSid.startsWith('AC')) {
      try {
        this.client = twilio(this.accountSid, this.apiKeySecret);
        console.log('✅ Twilio Client initialized with Account SID & Token!');
      } catch (err) {
        console.error('❌ Twilio initialization error:', err.message);
        this.client = null;
      }
    } else {
      console.log('⚠️ Twilio Notice: API Key SID and Secret set, awaiting TWILIO_ACCOUNT_SID (starts with AC...) and TWILIO_PHONE_NUMBER.');
      this.client = null;
    }
  }

  isConfigured() {
    return !!(this.client && this.fromPhone);
  }

  getStatus() {
    return {
      hasApiKeySid: !!this.apiKeySid,
      apiKeySid: this.apiKeySid,
      hasApiKeySecret: !!this.apiKeySecret,
      hasAccountSid: !!this.accountSid,
      accountSid: this.accountSid ? `${this.accountSid.substring(0, 6)}...` : '',
      hasPhoneNumber: !!this.fromPhone,
      phoneNumber: this.fromPhone || 'Not configured yet',
      isReady: this.isConfigured(),
      missingFields: [
        ifNot(this.apiKeySid, 'TWILIO_API_KEY_SID (SK...)'),
        ifNot(this.apiKeySecret, 'TWILIO_API_KEY_SECRET'),
        ifNot(this.accountSid, 'TWILIO_ACCOUNT_SID (AC...)'),
        ifNot(this.fromPhone, 'TWILIO_PHONE_NUMBER (+1...)')
      ].filter(Boolean)
    };
  }

  updateConfig({ accountSid, twilioPhoneNumber, apiKeySid, apiKeySecret }) {
    if (accountSid !== undefined) this.accountSid = accountSid.trim();
    if (twilioPhoneNumber !== undefined) this.fromPhone = twilioPhoneNumber.trim();
    if (apiKeySid !== undefined) this.apiKeySid = apiKeySid.trim();
    if (apiKeySecret !== undefined) this.apiKeySecret = apiKeySecret.trim();

    process.env.TWILIO_ACCOUNT_SID = this.accountSid;
    process.env.TWILIO_PHONE_NUMBER = this.fromPhone;
    process.env.TWILIO_API_KEY_SID = this.apiKeySid;
    process.env.TWILIO_API_KEY_SECRET = this.apiKeySecret;

    // Update .env file on disk
    try {
      const envPath = path.join(__dirname, '..', '.env');
      let envContent = fs.readFileSync(envPath, 'utf8');

      envContent = updateEnvKey(envContent, 'TWILIO_API_KEY_SID', this.apiKeySid);
      envContent = updateEnvKey(envContent, 'TWILIO_API_KEY_SECRET', this.apiKeySecret);
      envContent = updateEnvKey(envContent, 'TWILIO_ACCOUNT_SID', this.accountSid);
      envContent = updateEnvKey(envContent, 'TWILIO_PHONE_NUMBER', this.fromPhone);

      fs.writeFileSync(envPath, envContent);
    } catch (e) {
      console.error('Notice updating .env with Twilio config:', e.message);
    }

    this.init();
    return this.getStatus();
  }

  /**
   * Send automated emergency Fall SMS to Caretaker
   */
  async sendEmergencySms({ to, userName, latitude, longitude, mapsUrl }) {
    const gMaps = mapsUrl || `https://maps.google.com/?q=${latitude},${longitude}`;
    const body = `🚨 CRITICAL FALL ALERT: ${userName || 'Your ward'} has fallen! IoT impact sensor triggered. Live GPS Location: ${gMaps}`;
    return this.sendCustomSms({ to, message: body });
  }

  /**
   * Send Family Pairing Code via SMS to Parent
   */
  async sendPairingCodeSms({ to, pairingCode, childName }) {
    const body = `👓 THIRDEYE ASSISTIVE VISION: Your ward ${childName || 'Alex'} has requested family pairing. Your 6-digit connection code is: ${pairingCode}. Open your Caretaker app and enter this code to connect.`;
    return this.sendCustomSms({ to, message: body });
  }

  /**
   * Send Hazard Obstacle Alert via SMS
   */
  async sendHazardAlertSms({ to, userName, hazardDescription, latitude, longitude }) {
    const gMaps = `https://maps.google.com/?q=${latitude},${longitude}`;
    const body = `⚠️ HAZARD DETECTED: Moondream AI detected danger ahead for ${userName || 'your ward'}: "${hazardDescription}". Current GPS: ${gMaps}`;
    return this.sendCustomSms({ to, message: body });
  }

  /**
   * General SMS Dispatcher
   */
  async sendCustomSms({ to, message }) {
    if (!this.client || !this.fromPhone) {
      console.log(`[Twilio Simulation] SMS to ${to}: ${message}`);
      return {
        sent: false,
        simulated: true,
        recipient: to,
        messageContent: message,
        info: 'Twilio active in simulation mode. Add TWILIO_ACCOUNT_SID and TWILIO_PHONE_NUMBER for live SMS.'
      };
    }

    try {
      const msg = await this.client.messages.create({
        body: message,
        from: this.fromPhone,
        to
      });

      console.log(`✅ Twilio SMS dispatched to ${to}! SID: ${msg.sid}`);
      return { sent: true, sid: msg.sid, recipient: to };
    } catch (error) {
      console.error(`❌ Twilio SMS Error (${to}):`, error.message);
      return { sent: false, error: error.message, recipient: to };
    }
  }

  /**
   * Place an automated emergency voice phone call to Caretaker
   */
  async makeEmergencyCall({ to, userName, latitude, longitude }) {
    const messageText = `
      Emergency alert! Emergency alert!
      Your ward, ${userName || 'the visually impaired user'}, has suffered a sudden fall confirmed by Smart Vision Goggles sensors.
      Immediate medical assistance is requested.
      Please check the Caretaker Guardian application to review recent camera snapshots and GPS coordinates.
      Repeating: Critical fall alert for ${userName || 'the visually impaired user'}.
    `;
    return this.makeCustomVoiceCall({ to, messageText });
  }

  /**
   * General Voice Call with Text-to-Speech
   */
  async makeCustomVoiceCall({ to, messageText }) {
    if (!this.client || !this.fromPhone) {
      console.log(`[Twilio Simulation] Voice Call to ${to}: ${messageText.trim()}`);
      return {
        called: false,
        simulated: true,
        recipient: to,
        info: 'Twilio active in simulation mode. Add TWILIO_ACCOUNT_SID and TWILIO_PHONE_NUMBER for live calls.'
      };
    }

    try {
      const twiml = `
        <Response>
          <Pause length="1"/>
          <Say voice="alice" language="en-US">
            ${messageText}
          </Say>
          <Pause length="2"/>
          <Say voice="alice" language="en-US">
            ${messageText}
          </Say>
        </Response>
      `;

      const call = await this.client.calls.create({
        twiml,
        to,
        from: this.fromPhone
      });

      console.log(`✅ Twilio Voice Call dialed to ${to}! SID: ${call.sid}`);
      return { called: true, sid: call.sid, recipient: to };
    } catch (error) {
      console.error(`❌ Twilio Call Error (${to}):`, error.message);
      return { called: false, error: error.message, recipient: to };
    }
  }
}

function ifNot(condition, label) {
  return condition ? null : label;
}

function updateEnvKey(content, key, value) {
  const regex = new RegExp(`^${key}=.*$`, 'm');
  if (regex.test(content)) {
    return content.replace(regex, `${key}=${value}`);
  } else {
    return `${content.trim()}\n${key}=${value}\n`;
  }
}

const twilioService = new TwilioService();
module.exports = twilioService;
