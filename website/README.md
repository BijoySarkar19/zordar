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

## Sound

Every sound is made in the browser by the code in `index.html`. There are no sound files, nothing plays until the visitor taps something, and a button turns sound off.
