# Licensing

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**The template is MIT-0, and its copyright is its owner's.** Under MIT every
app built from the template would have to carry its notice; MIT-0 drops that,
so README's step 6 can tell a new app to replace `LICENSE` outright. The
first commit came from a university email address, but the template has
always been the owner's personal project, made outside any university
employment, grant or course, so `LICENSE` names the owner alone. *Revisit
when:* the owner wants attribution from derived apps, or the university
raises a claim.

**Images are run, not distributed.** The MySQL image, and the Debian and
Alpine userlands under the backend and nginx images, contain GPL and LGPL
code; Dramatiq is LGPL-3.0, installed unmodified. Two backend packages,
`ordered-set` (MIT) and `ua-parser-builtins` (Apache-2.0), ship no license
file in their wheels. Running all of it on the operator's own servers
creates no duty: source offers and notices apply to copies handed to others.
`deploy.sh` builds the images on the server and pushes them nowhere, and a
private registry for one's own deploys is not distribution either. The
frontend's notices do ship (`third-party-licenses.txt`), since every visitor
receives the bundle. *Revisit when:* images are pushed anywhere others can
pull them, shipped to anyone else to run, or Dramatiq is patched.

**Redis 8 is used unmodified under its tri-license** (RSALv2, SSPLv1 or
AGPLv3). The stack runs `redis:8.10-alpine` unmodified as a private store
users never reach, which none of the three restricts. *Revisit when:* Redis
is modified or offered to customers as a service, or a lawyer prefers Valkey
(BSD-3-Clause).

**Legal placeholders are not enforced at build.** Nothing stops a production
image from serving the placeholder `OPERATOR` values in
`frontend/src/appInfo.ts`, `contact@example.com` in `security.txt`, or the
"Placeholder" banner on the legal pages. `docs/personal-data.md`'s "Before
launch" list is the only safeguard: a build check would have to tell the
production image apart from the test stack's, which serves the same
placeholders on purpose. *Revisit when:* the first real deployment is
prepared.
