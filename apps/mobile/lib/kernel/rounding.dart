/// [value] rounded to one decimal place, the precision of quantities and product values (BR-003, FR-008).
double roundToOneDecimal(double value) => (value * 10).round() / 10;
