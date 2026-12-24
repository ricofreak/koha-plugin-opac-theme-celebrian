// Placeholder text in the main search box. Koha sets it again after the page
// loads, from the selected search type, so change it there too.
const searchBox = document.getElementById("translControl1");
if (searchBox && celebrian.search_placeholder) {
    searchBox.placeholder = celebrian.search_placeholder;
    const allFields = document.querySelector("#masthead_search option[value='']");
    if (allFields) allFields.dataset.placeholder = celebrian.search_placeholder;
}

// Library name, in the header next to the logo or just below the header
const nameAfter = document.getElementById(celebrian.library_name_position === "below" ? "header-region" : "logo");
if (nameAfter && celebrian.library_name) {
    const libraryName = document.createElement("div");
    libraryName.id = "celebrian-library-name";
    libraryName.textContent = celebrian.library_name;
    nameAfter.after(libraryName);
}
