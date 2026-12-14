package com.letnote.dto.tag;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public class UpdateTagRequest {

    @NotBlank(message = "Tag name is required")
    @Size(max = 80, message = "Tag name must not exceed 80 characters")
    private String name;

    @Pattern(
            regexp = "^#[0-9A-Fa-f]{6}$",
            message = "Color must be a hex value such as #2563EB"
    )
    private String color;

    public UpdateTagRequest() {
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getColor() {
        return color;
    }

    public void setColor(String color) {
        this.color = color;
    }
}