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

## Sound

Every sound is made in the browser by the code in `index.html`. There are no sound files, nothing plays until the visitor taps something, and a button turns sound off.
