/* waitlist.js sets the label and target of every [data-signin] button on load.
   The flag needs no HTML edit for visitors who run scripts.
   Static HTML in index.html, pricing.html and gate.html shows the waitlist
   state before the script runs and for visitors without scripts.
   .github/tests/test-waitlist.sh reads signinOpen from this file.
   The "Log in" link in the header of every page has data-login. waitlist.js
   points it at the waitlist while signinOpen is false and at the app when it
   is true. When signinOpen is true, edit its static href in every page too.
   When signinOpen is true, edit the three buttons with data-signin in
   index.html, pricing.html and gate.html so the static label matches.
   Change the label and href. data-waitlist keeps the waitlist target.
   The test then expects the label that matches the flag.
   waitlistEndpoint   The full URL that receives the form (HTTP POST, JSON).
                      An empty value means the endpoint is not live yet.
                      If a Content-Security-Policy is added later, its
                      connect-src must allow the origin of this URL when it
                      is on another origin.
   topBarLink         #216. The target of the top-bar button on every page.
                      An empty value keeps the booking link (the switch is off).
                      Set it to the rollout page URL to point the button there.
                      site-switches.js applies it. The label stays the same.
   briefEndpoint      #221. The full URL that receives the brief request form
                      on the home page (HTTP POST, JSON: email, page, website).
                      An empty value hides the "Make the case" section and
                      sends no request. If a Content-Security-Policy is added
                      later, its connect-src must allow the origin of this URL.
   creatorVideo       #216. The video on the creator page, Examples section.
                      id is the video id on the video host, title is its title.
                      An empty id keeps the "No examples yet" text and loads no
                      player. With an id, the page shows a title and a
                      thumbnail, and loads the player from the privacy-enhanced
                      (no-cookie) domain only after a click.
                      Before you set an id, add the video host to "Who receives
                      your data" in privacy.html. The thumbnail and the player
                      send the visitor's IP address to the host. */
window.APEXYARD_SITE = {
  signinOpen: false,
  waitlistEndpoint: '',
  topBarLink: '',
  briefEndpoint: '',
  creatorVideo: { id: '', title: '' }
};
