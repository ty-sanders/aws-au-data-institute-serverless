# Data Generation Scripts

This directory contains scripts for generating synthetic datasets and managing workshop data.

## Scripts

### `generate_sample_data.py`

Generates synthetic e-commerce transaction data with realistic patterns and geographic partitioning.

#### Features

- **Realistic Data**: Generates transaction data with realistic price distributions, regional preferences, and temporal patterns
- **Geographic Partitioning**: Creates data partitioned by year and region for efficient querying
- **Configurable**: Adjustable number of transactions, regions, and time periods
- **Reproducible**: Uses random seeds for consistent data generation
- **Summary Statistics**: Automatically generates dataset summary and statistics

#### Usage

```bash
# Install dependencies
pip install -r scripts/requirements.txt

# Generate default dataset (5,000 transactions per partition)
python scripts/generate_sample_data.py

# Generate larger dataset
python scripts/generate_sample_data.py --transactions-per-partition 10000

# Specify custom output directory
python scripts/generate_sample_data.py --output-dir /path/to/output

# Use custom random seed
python scripts/generate_sample_data.py --seed 123
```

#### Output Structure

```
data/sample-dataset/
├── year=2023/
│   ├── region=us-east/
│   │   └── data.parquet
│   ├── region=us-west/
│   │   └── data.parquet
│   ├── region=us-central/
│   │   └── data.parquet
│   └── region=us-south/
│       └── data.parquet
├── year=2024/
│   ├── region=us-east/
│   │   └── data.parquet
│   ├── region=us-west/
│   │   └── data.parquet
│   ├── region=us-central/
│   │   └── data.parquet
│   └── region=us-south/
│       └── data.parquet
└── dataset_summary.json
```

#### Data Schema

| Column | Type | Description |
|--------|------|-------------|
| `timestamp` | datetime | Transaction timestamp |
| `customer_id` | string | Unique customer identifier (CUST_XXXXXX) |
| `product_id` | string | Product identifier (PROD_XXXX) |
| `amount` | float | Transaction amount in USD |
| `region` | string | Geographic region (us-east, us-west, us-central, us-south) |
| `category` | string | Product category (Electronics, Clothing, etc.) |

#### Regional Preferences

The generator includes realistic regional preferences:

- **US East**: Higher preference for Electronics, Books, Beauty
- **US West**: Higher preference for Electronics, Sports, Health
- **US Central**: Higher preference for Automotive, Home & Garden, Food
- **US South**: Higher preference for Clothing, Sports, Food

#### Product Categories

- Electronics ($50-$2,000)
- Clothing ($20-$300)
- Home & Garden ($15-$500)
- Books ($10-$50)
- Sports ($25-$400)
- Beauty ($15-$150)
- Automotive ($30-$800)
- Toys ($10-$100)
- Food ($5-$80)
- Health ($20-$200)

## Development

### Adding New Scripts

When adding new data generation scripts:

1. Follow the same naming convention (`generate_*.py`)
2. Include comprehensive docstrings and comments
3. Add command-line argument parsing
4. Include error handling and validation
5. Update this README with usage instructions

### Testing Scripts

```bash
# Test with small dataset
python scripts/generate_sample_data.py --transactions-per-partition 100 --output-dir test-data

# Verify output structure
ls -la test-data/

# Check data quality
python -c "import pandas as pd; df = pd.read_parquet('test-data/year=2023/region=us-east/data.parquet'); print(df.info()); print(df.head())"
```

### Performance Considerations

- Default settings generate ~40,000 total records across 8 partitions
- Each partition file is typically 200-500 KB
- Generation time is approximately 10-30 seconds depending on system
- Memory usage scales with `transactions_per_partition` parameter

## Integration with Workshop

The generated data is designed to work seamlessly with:

- **S3 Data Lake**: Upload to S3 with preserved partitioning structure
- **Analytics Functions**: Query efficiently using partition pruning
- **Performance Testing**: Realistic data sizes for meaningful performance comparisons
- **Educational Examples**: Diverse data patterns for various analytics scenarios