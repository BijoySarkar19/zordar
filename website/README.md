# ZORDAR website

`landing/` is the finished landing page. It is plain HTML, CSS and JavaScript, so there is nothing to build. The [website specification](../docs/WEBSITE.md) says what it must do.

## See it on your computer

```bash
cd website/landing
python3 -m http.server 8000
```

Then open <http://localhost:8000>.

## Put it on Vercel

1. In Vercel, choose **Add New**, then **Project**, and import this repository.
2. Set the root directory to `website/landing`. Choose **Other** as the framework, with no build command.
3. Name the project `zordar`, so the address becomes `zordar.vercel.app` if it is free.
4. Turn on **Web Analytics** for the project.

If the address is different, change `https://zordar.vercel.app` in `index.html`, `sitemap.xml` and `robots.txt`.

## The download page

`app/` is the download and install page, also plain HTML. Follow the same steps with the root directory `website/app` and the project name `zordar-app`. If the address is different, change `https://zordar-app.vercel.app` in its `index.html`, `sitemap.xml` and `robots.txt`.

The page asks GitHub for the newest release each time it opens, so a new version needs no change here. Before the first release the button says "Follow on GitHub". The release must contain a file called exactly `ZORDAR.apk`.

After the first release, change the landing page's "Follow on GitHub" button to "Download" with a link to the download page.

## Run it with Docker

One image holds both sites. It is public on Docker Hub as [`bijoysarkar19/zordar-website`](https://hub.docker.com/r/bijoysarkar19/zordar-website), for Intel and ARM computers. The game itself is a phone app, so it does not run in Docker.

```powershell
docker run -d --name zordar-website --restart unless-stopped --read-only --tmpfs /tmp -p 127.0.0.1:8080:8080 -p 127.0.0.1:8081:8081 bijoysarkar19/zordar-website:0.1.0
```

The landing page is at <http://localhost:8080> and the download page at <http://localhost:8081>. Only your own computer can open them. To remove it, run `docker rm -f zordar-website`.

## Run it with Kubernetes

Run these from the main project folder. Everything goes in its own `zordar` namespace.

```powershell
kubectl apply -f website/kubernetes.yaml
kubectl -n zordar port-forward svc/website 9080:8080 9081:8081
```

While the last command runs, open <http://localhost:9080> and <http://localhost:9081>. To remove it, run `kubectl delete namespace zordar`.

### Publish a new version

Change the version in `Dockerfile`, `kubernetes.yaml` and the commands above. Then, signed in to Docker Hub as the owner:

```powershell
docker build --provenance=false --platform linux/amd64,linux/arm64 -t bijoysarkar19/zordar-website:0.2.0 -t bijoysarkar19/zordar-website:latest website
docker push bijoysarkar19/zordar-website:0.2.0
docker push bijoysarkar19/zordar-website:latest
```

## Sound

Every sound is made in the browser by the code in `index.html`. There are no sound files, nothing plays until the visitor taps something, and a button turns sound off.
