package main

import (
	"fmt"
	"os"

	"github.com/klauspost/compress/zstd"
)

func compress(input, output string) error {
	raw, err := os.ReadFile(input)
	if err != nil {
		return err
	}
	encoder, err := zstd.NewWriter(nil, zstd.WithEncoderLevel(zstd.SpeedBestCompression))
	if err != nil {
		return err
	}
	defer encoder.Close()
	data := encoder.EncodeAll(raw, []byte("VRTX\x0a"))
	file, err := os.OpenFile(output, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0644)
	if err != nil {
		return err
	}
	if _, err = file.Write(data); err != nil {
		file.Close()
		return err
	}
	return file.Close()
}

func main() {
	if len(os.Args) != 5 || os.Args[1] != "compress" || os.Args[3] != "10" {
		fmt.Fprintln(os.Stderr, "Usage: vrtx compress INPUT 10 OUTPUT")
		os.Exit(2)
	}
	if err := compress(os.Args[2], os.Args[4]); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
