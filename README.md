pptx2txt
========

pptx2txt is a tool that converts PowerPoint `.pptx` format to text.

Requirements
------------

pptx2txt requires python-pptx.
Install the tested versions pinned in `requirements.txt` from the project root directory (where this README.md is located).

Windows:

```console
py -m pip install -r requirements.txt
```

You can instead run `setup.bat`, which also installs pywin32 and adds a shortcut to SendTo (see Tips).

Linux/macOS:

```console
python3 -m pip install -r requirements.txt
```

Usage
-----

To convert `.pptx` files to text, run the following command:

Windows:

```console
py pptx2txt.py [--skip-media] [files ...]
```

Linux/macOS:

```console
python3 pptx2txt.py [--skip-media] [files ...]
```

The output will be saved as `.txt` files in the same directory as the input files.

If conversion fails with a `Bad CRC-32` error for an embedded image, audio file or video, try `--skip-media`:

```console
python3 pptx2txt.py --skip-media slides.pptx
```

This option skips all entries under `ppt/media/` for each input file and leaves the original presentation unchanged.
CRC errors in other entries, including slide text, still stop conversion.

Tips
----

If you are using Windows, you may find it useful to add a shortcut to SendTo by running `setup.bat` or by doing the following

```console
py -m pip install pywin32
py create_sendto_shortcut.py
```

Author
------

[Shinichi Akiyama](https://github.com/shakiyam)

License
-------

[MIT License](https://opensource.org/licenses/mit)

The MIT License applies only to the files in this repository. The image also contains other software under its own licenses.
