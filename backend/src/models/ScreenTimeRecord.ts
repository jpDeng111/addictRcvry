import mongoose, { Document, Schema } from 'mongoose';

export interface IScreenTimeRecord extends Document {
  _id: mongoose.Types.ObjectId;
  userId: mongoose.Types.ObjectId;
  appName: string;
  bundleId: string;
  category: string;
  duration: number; // Duration in seconds
  startTime: Date;
  endTime: Date;
  date: string; // YYYY-MM-DD format for easy grouping
  createdAt: Date;
  updatedAt: Date;
}

const screenTimeRecordSchema = new Schema<IScreenTimeRecord>(
  {
    userId: {
      type: Schema.Types.ObjectId,
      ref: 'User',
      required: [true, 'User ID is required'],
      index: true
    },
    appName: {
      type: String,
      required: [true, 'App name is required'],
      trim: true
    },
    bundleId: {
      type: String,
      default: '',
      trim: true
    },
    category: {
      type: String,
      default: 'Other',
      enum: ['Social', 'Entertainment', 'Productivity', 'Games', 'Education', 'Health', 'Shopping', 'News', 'Other']
    },
    duration: {
      type: Number,
      required: [true, 'Duration is required'],
      min: [0, 'Duration cannot be negative']
    },
    startTime: {
      type: Date,
      required: [true, 'Start time is required']
    },
    endTime: {
      type: Date,
      required: [true, 'End time is required']
    },
    date: {
      type: String,
      required: [true, 'Date is required'],
      index: true
    }
  },
  {
    timestamps: true
  }
);

// Compound index for efficient queries
screenTimeRecordSchema.index({ userId: 1, date: 1 });
screenTimeRecordSchema.index({ userId: 1, date: 1, appName: 1 });

// Static method to get today's total screen time for a user
screenTimeRecordSchema.statics.getTodayTotal = async function (userId: mongoose.Types.ObjectId): Promise<number> {
  const today = new Date().toISOString().split('T')[0];
  const result = await this.aggregate([
    { $match: { userId, date: today } },
    { $group: { _id: null, total: { $sum: '$duration' } } }
  ]);
  return result.length > 0 ? result[0].total : 0;
};

// Static method to get weekly stats
screenTimeRecordSchema.statics.getWeeklyStats = async function (userId: mongoose.Types.ObjectId): Promise<any[]> {
  const today = new Date();
  const weekAgo = new Date(today);
  weekAgo.setDate(weekAgo.getDate() - 7);
  
  return this.aggregate([
    {
      $match: {
        userId,
        startTime: { $gte: weekAgo, $lte: today }
      }
    },
    {
      $group: {
        _id: '$date',
        totalDuration: { $sum: '$duration' },
        apps: { $addToSet: '$appName' }
      }
    },
    { $sort: { _id: 1 } }
  ]);
};

const ScreenTimeRecord = mongoose.model<IScreenTimeRecord>('ScreenTimeRecord', screenTimeRecordSchema);

export default ScreenTimeRecord;
