# ZORDAR website

`landing/` is the whole website: the landing page (`index.html`), the download page (`download.html`), and the privacy, terms, safety and licence pages. It is plain HTML, CSS and JavaScript, so there is nothing to build. The [website specification](../docs/WEBSITE.md) says what it must do.

## See it on your computer

```bash
cd website/landing
python3 -m http.server 8000
```

Then open <http://localhost:8000>.

## Put it on Vercel

1. In Vercel, choose **Add New**, then **Project**, and import this repository.
2. Set the root directory to `website/landing`. Choose **Other** as the framework, with no build command.
3. Name the project `zordar-game`, so the address becomes `zordar-game.vercel.app` if it is still free.
4. Turn on **Web Analytics** for the project.

If the address is different, change `https://zordar-game.vercel.app` in `index.html`, `download.html`, `sitemap.xml`, `robots.txt`, `scripts/make_legal_pages.py` and `.github/workflows/release.yml`, then run the script.

## The download page

The page asks GitHub for the newest release each time it opens, so a new version needs no change here. Before the first release the button says "Follow on GitHub". The release must contain a file called exactly `ZORDAR.apk`.

## The header and footer

Every page has the same ones. Their HTML is in `scripts/make_legal_pages.py`, and their style is in `landing/assets/frame.css`. After a change, run the script below. It writes them into every page.

## Privacy, Terms, Safety and Licence

The site shows the full text of each. Do not edit those pages. Change `PRIVACY.md`, `TERMS.md`, `SAFETY.md`, `LICENSE` or `LICENSE-ART.md` in the main folder, then run this:

```powershell
python scripts/make_legal_pages.py
```

GitHub's checks fail if a page and its document differ.

## Run it with Docker

The website is also a public image on Docker Hub, [`bijoysarkar19/zordar-website`](https://hub.docker.com/r/bijoysarkar19/zordar-website), for Intel and ARM computers. The game itself is a phone app, so it does not run in Docker.

```powershell
docker run -d --name zordar-website --restart unless-stopped --read-only --tmpfs /tmp -p 127.0.0.1:8080:8080 bijoysarkar19/zordar-website:0.3.0
```

Then open <http://localhost:8080>. Only your own computer can open it. To remove it, run `docker rm -f zordar-website`.

## Run it with Kubernetes

Run these from the main project folder. Everything goes in its own `zordar` namespace.

```powershell
kubectl apply -f website/kubernetes.yaml
kubectl -n zordar port-forward svc/website 9080:8080
```

While the last command runs, open <http://localhost:9080>. To remove it, run `kubectl delete namespace zordar`.

### Publish a new version

Change the version in `Dockerfile`, `kubernetes.yaml` and the commands here. Then, signed in to Docker Hub as the owner:

```powershell
docker build --provenance=false --platform linux/amd64,linux/arm64 -t bijoysarkar19/zordar-website:0.3.0 -t bijoysarkar19/zordar-website:latest website
docker push bijoysarkar19/zordar-website:0.3.0
docker push bijoysarkar19/zordar-website:latest
```

## Sound

Every sound is made in the browser by the code in `index.html`. There are no sound files, nothing plays until the visitor taps something, and a button turns sound off.
